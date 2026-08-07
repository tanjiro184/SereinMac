import Foundation

actor ActionExecutor {
    private let fileManager: FileManager
    private let resolver: PathResolver
    private let safetyPolicy: SafetyPolicy
    private let recoveryRoot: URL
    private let planner: FileTargetPlanner

    init(
        fileManager: FileManager = .default,
        resolver: PathResolver = PathResolver(),
        safetyPolicy: SafetyPolicy = SafetyPolicy(),
        recoveryRoot: URL? = nil
    ) {
        let resolvedRecoveryRoot = recoveryRoot ?? resolver.homeURL
            .appendingPathComponent("Library/Application Support/Serein/Recovery", isDirectory: true)
        self.fileManager = fileManager
        self.resolver = resolver
        self.safetyPolicy = safetyPolicy
        self.recoveryRoot = resolvedRecoveryRoot
        self.planner = FileTargetPlanner(
            fileManager: fileManager,
            resolver: resolver,
            safetyPolicy: safetyPolicy,
            recoveryRoot: resolvedRecoveryRoot
        )
    }

    func execute(
        plan: ExecutionPlan,
        actions: [MaintenanceAction],
        dryRun: Bool,
        authorization: SafetyAuthorization?,
        criticalActionsEnabled: Bool
    ) async throws -> ExecutionOutcome {
        try safetyPolicy.validatePlan(plan, actions: actions)
        if !dryRun {
            try safetyPolicy.validate(
                actions: actions,
                authorization: authorization,
                criticalActionsEnabled: criticalActionsEnabled
            )
        }

        let runID = UUID()
        let startedAt = Date()
        var manifest: RecoveryManifest?
        var manifestPath: String?
        var stagedBytes: Int64 = 0
        var permanentlyRemovedBytes: Int64 = 0
        var commandCount = 0
        var failedOperations = 0
        var skipped = 0
        var notes: [String] = []

        for (action, plannedAction) in zip(actions, plan.actions) {
            guard !Task.isCancelled else {
                failedOperations += 1
                notes.append("Execution was cancelled; the recovery journal was preserved.")
                break
            }

            switch plannedAction.operation {
            case .inspect:
                notes.append("\(action.title): read-only insight; no action was needed.")

            case .recoverableCleanup:
                if dryRun {
                    notes.append("Would stage \(plannedAction.fileTargets.count) exact target\(plannedAction.fileTargets.count == 1 ? "" : "s") for \(action.title).")
                    continue
                }
                for target in plannedAction.fileTargets {
                    guard !Task.isCancelled else { break }
                    let candidate = URL(fileURLWithPath: target.path).standardizedFileURL
                    do {
                        try planner.revalidateCleanupTarget(target)
                        let destination = recoveryDestination(
                            runID: runID,
                            actionID: action.id,
                            source: candidate
                        )
                        try fileManager.createDirectory(
                            at: destination.deletingLastPathComponent(),
                            withIntermediateDirectories: true
                        )
                        let item = RecoveryItem(
                            id: UUID(), actionID: action.id,
                            originalPath: candidate.path, recoveryPath: destination.path,
                            bytes: target.bytes
                        )

                        if manifest == nil {
                            manifest = RecoveryManifest(
                                id: runID, planID: plan.id, createdAt: startedAt,
                                updatedAt: Date(), state: .preparing, items: []
                            )
                        }
                        manifest?.items.append(item)
                        manifest?.updatedAt = Date()
                        if let currentManifest = manifest {
                            manifestPath = try writeManifest(currentManifest).path
                        }

                        do {
                            try fileManager.moveItem(at: candidate, to: destination)
                            stagedBytes += target.bytes
                        } catch {
                            manifest?.items.removeAll { $0.id == item.id }
                            manifest?.updatedAt = Date()
                            if let currentManifest = manifest { _ = try? writeManifest(currentManifest) }
                            throw error
                        }
                    } catch {
                        skipped += 1
                        failedOperations += 1
                        notes.append("\(action.title): \(error.localizedDescription)")
                    }
                }

            case .command(let command):
                await runSequence(
                    [command], action: action, plannedAction: plannedAction, dryRun: dryRun,
                    commandCount: &commandCount, failedOperations: &failedOperations, notes: &notes
                )

            case .commands(let commands):
                await runSequence(
                    commands, action: action, plannedAction: plannedAction, dryRun: dryRun,
                    commandCount: &commandCount, failedOperations: &failedOperations, notes: &notes
                )

            case .preference(let spec):
                guard let selection = plannedAction.preferenceSelection else {
                    failedOperations += 1
                    notes.append("\(action.title): \(SereinError.preferenceSelectionMissing(action.id).localizedDescription)")
                    break
                }
                guard let option = spec.option(id: selection) else {
                    failedOperations += 1
                    notes.append("\(action.title): \(SereinError.unknownPreferenceOption(selection).localizedDescription)")
                    break
                }

                if dryRun {
                    notes.append("Would set \(spec.domain) \(spec.key) to “\(option.label)”.")
                    for command in PreferenceCommandFactory.applyCommands(for: spec, option: option) {
                        notes.append("Would run: \(command.preview)")
                    }
                    break
                }

                // L'écriture doit réussir ; la relance des processus est
                // tolérante, `killall` échouant si l'app n'est pas lancée.
                let writeCommand = PreferenceCommandFactory.writeCommand(for: spec, option: option)
                do {
                    for guardTarget in plannedAction.guardTargets {
                        try planner.revalidateGuardTarget(guardTarget)
                    }
                    let target = try plannedExecutable(in: plannedAction, command: writeCommand)
                    _ = try await run(writeCommand, executablePath: target.path)
                    commandCount += 1
                    notes.append("Set \(spec.domain) \(spec.key) to “\(option.label)”.")

                    for relaunch in PreferenceCommandFactory.relaunchCommands(for: spec) {
                        do {
                            let relaunchTarget = try plannedExecutable(in: plannedAction, command: relaunch)
                            _ = try await run(relaunch, executablePath: relaunchTarget.path)
                            commandCount += 1
                        } catch {
                            notes.append("\(action.title): \(relaunch.arguments.first ?? "process") was not running; nothing to relaunch.")
                        }
                    }
                } catch {
                    failedOperations += 1
                    notes.append("\(action.title): \(error.localizedDescription)")
                }

            case .special(.purgeRecoveryVault):
                if dryRun {
                    let bytes = plannedAction.guardTargets.first?.bytes ?? 0
                    notes.append("Would permanently purge \(ByteCountFormatter.serein.string(fromByteCount: bytes)) from Serein Recovery.")
                } else if let target = plannedAction.guardTargets.first {
                    do {
                        guard target.path == recoveryRoot.standardizedFileURL.path else {
                            throw SereinError.planMismatch
                        }
                        try planner.revalidateGuardTarget(target)
                        try fileManager.removeItem(at: recoveryRoot)
                        permanentlyRemovedBytes += target.bytes
                        notes.append("Serein Recovery was permanently purged.")
                    } catch {
                        failedOperations += 1
                        notes.append("\(action.title): \(error.localizedDescription)")
                    }
                } else {
                    notes.append("Serein Recovery was already empty.")
                }
            }
            notes.append(contentsOf: plannedAction.notes)
        }

        if !dryRun, var committedManifest = manifest {
            committedManifest.state = .committed
            committedManifest.updatedAt = Date()
            do {
                manifestPath = try writeManifest(committedManifest).path
            } catch {
                failedOperations += 1
                notes.append("Recovery journal remained in preparing state: \(error.localizedDescription)")
            }
        }

        return ExecutionOutcome(
            id: runID, planID: plan.id, startedAt: startedAt, completedAt: Date(),
            actionIDs: actions.map(\.id), dryRun: dryRun,
            plannedItems: plan.fileTargetCount, plannedBytes: plan.candidateBytes,
            movedItems: manifest?.items.count ?? 0, stagedBytes: stagedBytes,
            permanentlyRemovedBytes: permanentlyRemovedBytes,
            commandCount: commandCount, failedOperations: failedOperations,
            skippedItems: skipped, notes: notes, manifestPath: manifestPath
        )
    }

    func restore(manifestPath: String) throws -> Int {
        let manifestURL = URL(fileURLWithPath: manifestPath).standardizedFileURL
        try validateRecoveryPath(manifestURL)
        let manifestValues = try manifestURL.resourceValues(forKeys: [.isSymbolicLinkKey])
        guard manifestValues.isSymbolicLink != true else {
            throw SereinError.unsafePath(manifestURL.path)
        }

        let data = try Data(contentsOf: manifestURL)
        let manifest = try JSONDecoder.serein.decode(RecoveryManifest.self, from: data)
        var restored = 0
        for item in manifest.items.reversed() {
            let source = URL(fileURLWithPath: item.recoveryPath).standardizedFileURL
            let destination = URL(fileURLWithPath: item.originalPath).standardizedFileURL
            guard fileManager.fileExists(atPath: source.path) else { continue }
            try validateRecoveryPath(source)
            let sourceValues = try source.resourceValues(forKeys: [.isSymbolicLinkKey])
            guard sourceValues.isSymbolicLink != true else {
                throw SereinError.unsafePath(source.path)
            }
            guard !fileManager.fileExists(atPath: destination.path) else {
                throw SereinError.restoreConflict(destination.path)
            }
            try safetyPolicy.validateResolvedPath(
                destination,
                homeURL: resolver.homeURL,
                temporaryURL: resolver.temporaryURL,
                recoveryURL: recoveryRoot
            )
            try fileManager.createDirectory(
                at: destination.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try fileManager.moveItem(at: source, to: destination)
            restored += 1
        }
        return restored
    }

    private func recoveryDestination(runID: UUID, actionID: String, source: URL) -> URL {
        let safeActionID = actionID.replacingOccurrences(of: "/", with: "-")
        let filename = "\(UUID().uuidString)-\(source.lastPathComponent)"
        return recoveryRoot
            .appendingPathComponent(runID.uuidString, isDirectory: true)
            .appendingPathComponent(safeActionID, isDirectory: true)
            .appendingPathComponent(filename)
    }

    private func validateRecoveryPath(_ url: URL) throws {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        let recoveryPath = recoveryRoot.standardizedFileURL.resolvingSymlinksInPath().path
        guard path.hasPrefix(recoveryPath + "/") else {
            throw SereinError.unsafePath(path)
        }
    }

    private func writeManifest(_ manifest: RecoveryManifest) throws -> URL {
        let runDirectory = recoveryRoot.appendingPathComponent(manifest.id.uuidString, isDirectory: true)
        try fileManager.createDirectory(at: runDirectory, withIntermediateDirectories: true)
        let url = runDirectory.appendingPathComponent("manifest.json")
        let data = try JSONEncoder.serein.encode(manifest)
        try data.write(to: url, options: [.atomic])
        return url
    }

    /// Exécute une suite de commandes gelées dans le plan. La première qui
    /// échoue interrompt la suite : enchaîner après une erreur reviendrait à
    /// agir sur un état différent de celui qui a été relu.
    private func runSequence(
        _ commands: [CommandSpec],
        action: MaintenanceAction,
        plannedAction: PlannedAction,
        dryRun: Bool,
        commandCount: inout Int,
        failedOperations: inout Int,
        notes: inout [String]
    ) async {
        if dryRun {
            for command in commands { notes.append("Would run: \(command.preview)") }
            return
        }

        do {
            for guardTarget in plannedAction.guardTargets {
                try planner.revalidateGuardTarget(guardTarget)
            }
            if action.id == "critical.empty-trash" {
                let expectedTrashGuards = plannedAction.guardTargets.filter {
                    $0.rule.label == "Trash inventory guard"
                }
                let currentTrashGuards = try planner.refreshedTrashGuards(actionID: action.id)
                guard guardsMatch(expectedTrashGuards, currentTrashGuards) else {
                    throw SereinError.stalePlan
                }
            }
            for command in commands {
                guard !Task.isCancelled else { throw SereinError.commandFailed("cancelled") }
                let target = try plannedExecutable(in: plannedAction, command: command)
                let output = try await run(command, executablePath: target.path)
                commandCount += 1
                notes.append(output.isEmpty ? "Completed: \(command.preview)" : output)
            }
        } catch {
            failedOperations += 1
            notes.append("\(action.title): \(error.localizedDescription)")
        }
    }

    /// Retrouve, parmi les exécutables gelés dans le plan, celui qui correspond
    /// à cette commande précise. Une séquence en gèle plusieurs : on ne peut donc
    /// plus se contenter du premier garde rencontré.
    private func plannedExecutable(
        in plannedAction: PlannedAction,
        command: CommandSpec
    ) throws -> PlannedFileTarget {
        guard let target = plannedAction.guardTargets.first(where: {
            $0.rule.label == "Command executable" && command.executableCandidates.contains($0.path)
        }), fileManager.isExecutableFile(atPath: target.path) else {
            throw SereinError.planMismatch
        }
        return target
    }

    private func guardsMatch(_ expected: [PlannedFileTarget], _ current: [PlannedFileTarget]) -> Bool {
        let expectedMap = Dictionary(uniqueKeysWithValues: expected.map { ($0.path, $0.fingerprint) })
        let currentMap = Dictionary(uniqueKeysWithValues: current.map { ($0.path, $0.fingerprint) })
        return expectedMap == currentMap
    }

    private func run(_ command: CommandSpec, executablePath: String) async throws -> String {
        guard command.executableCandidates.contains(executablePath),
              fileManager.isExecutableFile(atPath: executablePath) else {
            throw SereinError.unavailableCommand(executablePath)
        }
        let arguments = command.arguments.map { $0 == "~" ? resolver.homeURL.path : $0 }
        if command.privileged {
            return try await runPrivileged(executablePath: executablePath, arguments: arguments)
        }
        return try await launch(executable: executablePath, arguments: arguments)
    }

    // MARK: - Élévation de privilèges
    //
    // macOS n'offre que deux façons d'exécuter en root depuis une application :
    // un assistant privilégié installé par SMJobBless — qui exige un certificat
    // Developer ID — ou `osascript` et son `do shell script … with administrator
    // privileges`, qui affiche la fenêtre d'authentification du système.
    //
    // Serein retient la seconde, mais sans jamais construire de ligne de commande
    // à partir de texte libre : le vecteur d'arguments reste structuré jusqu'au
    // dernier moment, puis chaque élément est mis entre apostrophes. Aucune
    // valeur du catalogue ne peut donc s'échapper de son argument, et rien de ce
    // que saisit l'utilisateur n'atteint jamais un shell.

    private static let osascriptPath = "/usr/bin/osascript"

    private func runPrivileged(executablePath: String, arguments: [String]) async throws -> String {
        guard fileManager.isExecutableFile(atPath: Self.osascriptPath) else {
            throw SereinError.unavailableCommand(Self.osascriptPath)
        }
        let shellCommand = ([executablePath] + arguments)
            .map(Self.singleQuoted)
            .joined(separator: " ")
        let script = "do shell script \"\(Self.appleScriptEscaped(shellCommand))\" with administrator privileges"

        do {
            return try await launch(executable: Self.osascriptPath, arguments: ["-e", script])
        } catch SereinError.commandFailed(let message) {
            // AppleScript signale un refus par l'erreur -128.
            if message.contains("-128") || message.localizedCaseInsensitiveContains("User canceled") {
                throw SereinError.administratorAuthorizationDeclined
            }
            throw SereinError.commandFailed(message)
        }
    }

    /// Enferme une valeur dans une paire d'apostrophes, en refermant puis
    /// rouvrant la citation autour de chaque apostrophe interne. Le résultat ne
    /// peut contenir aucun métacaractère actif pour le shell.
    static func singleQuoted(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// Échappe la chaîne pour l'insérer dans un littéral AppleScript.
    static func appleScriptEscaped(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }

    private func launch(executable: String, arguments: [String]) async throws -> String {
        let captureURL = resolver.temporaryURL
            .appendingPathComponent("serein-command-\(UUID().uuidString).log")
        guard fileManager.createFile(atPath: captureURL.path, contents: nil) else {
            throw SereinError.commandFailed("Could not create a private output capture file.")
        }
        defer { try? fileManager.removeItem(at: captureURL) }

        let handle = try FileHandle(forWritingTo: captureURL)
        defer { try? handle.close() }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = handle
        process.standardError = handle
        try process.run()
        let deadline = Date().addingTimeInterval(300)
        while process.isRunning, Date() < deadline {
            if Task.isCancelled {
                process.terminate()
                process.waitUntilExit()
                throw SereinError.commandFailed("cancelled")
            }
            try await Task.sleep(nanoseconds: 200_000_000)
        }
        if process.isRunning {
            process.terminate()
            process.waitUntilExit()
            throw SereinError.commandFailed("timed out after 5 minutes")
        }
        try handle.synchronize()
        try handle.close()
        let readHandle = try FileHandle(forReadingFrom: captureURL)
        defer { try? readHandle.close() }
        let data = try readHandle.read(upToCount: 32_768) ?? Data()
        let fileSize = (try? fileManager.attributesOfItem(atPath: captureURL.path)[.size] as? NSNumber)?.intValue ?? data.count
        var output = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if fileSize > data.count { output += "\n[Output truncated locally by Serein.]" }
        guard process.terminationStatus == 0 else {
            throw SereinError.commandFailed(output.isEmpty ? "exit status \(process.terminationStatus)" : output)
        }
        return output
    }
}

extension JSONEncoder {
    static let serein: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
}

extension JSONDecoder {
    static let serein: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
