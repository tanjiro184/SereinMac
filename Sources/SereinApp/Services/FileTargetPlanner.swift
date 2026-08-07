import CryptoKit
import Darwin
import Foundation

struct FileTargetPlanner {
    private let fileManager: FileManager
    private let resolver: PathResolver
    private let safetyPolicy: SafetyPolicy
    let recoveryRoot: URL

    init(
        fileManager: FileManager = .default,
        resolver: PathResolver = PathResolver(),
        safetyPolicy: SafetyPolicy = SafetyPolicy(),
        recoveryRoot: URL? = nil
    ) {
        self.fileManager = fileManager
        self.resolver = resolver
        self.safetyPolicy = safetyPolicy
        self.recoveryRoot = recoveryRoot ?? resolver.homeURL
            .appendingPathComponent("Library/Application Support/Serein/Recovery", isDirectory: true)
    }

    /// `preferenceSelections` associe l'identifiant d'une action `.preference`
    /// à la valeur choisie dans l'interface. Elle est gelée dans le plan : ce qui
    /// a été relu est exactement ce qui sera appliqué, même si l'utilisateur
    /// change d'avis dans la bibliothèque entre la revue et l'exécution.
    func makePlan(
        for actions: [MaintenanceAction],
        preferenceSelections: [String: String] = [:]
    ) -> ExecutionPlan {
        let planned = actions.map { makePlannedAction($0, selection: preferenceSelections[$0.id]) }
        return ExecutionPlan(id: UUID(), createdAt: Date(), actions: planned)
    }

    func revalidateCleanupTarget(_ target: PlannedFileTarget) throws {
        let candidate = URL(fileURLWithPath: target.path).standardizedFileURL
        let ruleRoot = resolver.resolve(target.rule.location)
        try rejectSymbolicLink(ruleRoot)
        try safetyPolicy.validateResolvedPath(
            candidate,
            homeURL: resolver.homeURL,
            temporaryURL: resolver.temporaryURL,
            recoveryURL: recoveryRoot
        )
        try safetyPolicy.validateCandidate(candidate, under: ruleRoot, scope: target.rule.scope)
        let current = try fingerprint(candidate)
        guard current == target.fingerprint else { throw SereinError.stalePlan }
    }

    func revalidateGuardTarget(_ target: PlannedFileTarget) throws {
        let current = try fingerprint(URL(fileURLWithPath: target.path))
        guard current == target.fingerprint else { throw SereinError.stalePlan }
    }

    func refreshedTrashGuards(actionID: String) throws -> [PlannedFileTarget] {
        let inventory = try trashInventory(actionID: actionID)
        if let reason = inventory.blockingReason { throw SereinError.planBlocked(reason) }
        return inventory.guards
    }

    private func makePlannedAction(_ action: MaintenanceAction, selection: String?) -> PlannedAction {
        switch action.operation {
        case .inspect:
            return PlannedAction(
                actionID: action.id, operation: action.operation,
                fileTargets: [], guardTargets: [], observations: [], notes: [], blockingReason: nil
            )

        case .recoverableCleanup:
            return cleanupPlan(action)

        case .command(let command):
            return commandPlan(action, commands: [command])

        case .commands(let commands):
            return commandPlan(action, commands: commands)

        case .preference(let spec):
            return preferencePlan(action, spec: spec, selection: selection)

        case .special(.purgeRecoveryVault):
            return recoveryPurgePlan(action)
        }
    }

    /// Un réglage n'a pas de cible fichier : on gèle `defaults` (et `killall`
    /// quand un processus doit être relancé) de la même façon que pour une
    /// commande, et on note la valeur courante avant modification.
    private func preferencePlan(
        _ action: MaintenanceAction,
        spec: PreferenceSpec,
        selection: String?
    ) -> PlannedAction {
        guard let selection, let option = spec.option(id: selection) else {
            return PlannedAction(
                actionID: action.id, operation: action.operation,
                fileTargets: [], guardTargets: [], observations: [], notes: [],
                blockingReason: "No value was selected for this setting."
            )
        }

        var executables = [PreferenceCommandFactory.defaultsPath]
        if !spec.relaunch.isEmpty { executables.append(PreferenceCommandFactory.killallPath) }

        var guards: [PlannedFileTarget] = []
        for executable in executables {
            guard fileManager.isExecutableFile(atPath: executable) else {
                return PlannedAction(
                    actionID: action.id, operation: action.operation,
                    fileTargets: [], guardTargets: [], observations: [], notes: [],
                    blockingReason: "Required executable is unavailable: \(executable)"
                )
            }
            do {
                guards.append(PlannedFileTarget(
                    id: UUID(), actionID: action.id,
                    rule: PathRule(executable, scope: .item, label: "Command executable"),
                    path: executable, displayPath: executable,
                    fingerprint: try fingerprint(URL(fileURLWithPath: executable))
                ))
            } catch {
                return PlannedAction(
                    actionID: action.id, operation: action.operation,
                    fileTargets: [], guardTargets: [], observations: [], notes: [],
                    blockingReason: "Could not freeze the command executable: \(error.localizedDescription)"
                )
            }
        }

        return PlannedAction(
            actionID: action.id, operation: action.operation,
            fileTargets: [], guardTargets: guards, observations: [],
            notes: ["Will apply \(spec.domain) \(spec.key) → \(option.label)."],
            blockingReason: nil,
            preferenceSelection: option.id
        )
    }

    private func cleanupPlan(_ action: MaintenanceAction) -> PlannedAction {
        var targets: [PlannedFileTarget] = []
        var notes: [String] = []
        var blockingReasons: [String] = []

        for rule in action.scanRules {
            let root = resolver.resolve(rule.location)
            guard fileManager.fileExists(atPath: root.path) else { continue }
            do {
                try rejectSymbolicLink(root)
                for candidate in try candidates(for: root, scope: rule.scope) {
                    do {
                        try safetyPolicy.validateResolvedPath(
                            candidate,
                            homeURL: resolver.homeURL,
                            temporaryURL: resolver.temporaryURL,
                            recoveryURL: recoveryRoot
                        )
                        try safetyPolicy.validateCandidate(candidate, under: root, scope: rule.scope)
                        let snapshot = try fingerprint(candidate)
                        if let days = rule.minimumAgeDays {
                            let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
                            guard snapshot.newestTreeModificationDate <= cutoff else {
                                notes.append("Skipped a target containing data newer than \(days) days: \(displayPath(candidate))")
                                continue
                            }
                        }
                        targets.append(PlannedFileTarget(
                            id: UUID(), actionID: action.id, rule: rule,
                            path: candidate.standardizedFileURL.path,
                            displayPath: displayPath(candidate), fingerprint: snapshot
                        ))
                    } catch {
                        notes.append("Could not freeze \(displayPath(candidate)): \(error.localizedDescription)")
                    }
                }
            } catch {
                blockingReasons.append("\(rule.label): \(error.localizedDescription)")
            }
        }

        return PlannedAction(
            actionID: action.id, operation: action.operation,
            fileTargets: targets.sorted { $0.displayPath < $1.displayPath },
            guardTargets: [], observations: [], notes: notes,
            blockingReason: blockingReasons.isEmpty ? nil : blockingReasons.joined(separator: " · ")
        )
    }

    /// Gèle un exécutable par commande. Une séquence est traitée exactement comme
    /// une commande unique répétée : chaque binaire est résolu, vérifié exécutable
    /// et empreinté, de sorte qu'un remplacement entre la revue et l'exécution
    /// invalide le plan.
    private func commandPlan(_ action: MaintenanceAction, commands: [CommandSpec]) -> PlannedAction {
        var guards: [PlannedFileTarget] = []
        var seenPaths: Set<String> = []

        for command in commands {
            guard let executable = command.executableCandidates.first(where: fileManager.isExecutableFile(atPath:)) else {
                return PlannedAction(
                    actionID: action.id, operation: action.operation,
                    fileTargets: [], guardTargets: [], observations: [], notes: [],
                    blockingReason: "Required executable is unavailable: \(command.executableCandidates.joined(separator: ", "))"
                )
            }
            guard seenPaths.insert(executable).inserted else { continue }
            do {
                guards.append(PlannedFileTarget(
                    id: UUID(), actionID: action.id,
                    rule: PathRule(executable, scope: .item, label: "Command executable"),
                    path: executable, displayPath: executable,
                    fingerprint: try fingerprint(URL(fileURLWithPath: executable))
                ))
            } catch {
                return PlannedAction(
                    actionID: action.id, operation: action.operation,
                    fileTargets: [], guardTargets: [], observations: [], notes: [],
                    blockingReason: "Could not freeze the command executable: \(error.localizedDescription)"
                )
            }
        }

        if action.id == "critical.empty-trash" {
            do {
                let inventory = try trashInventory(actionID: action.id)
                return PlannedAction(
                    actionID: action.id, operation: action.operation,
                    fileTargets: [], guardTargets: guards + inventory.guards,
                    observations: inventory.observations, notes: inventory.notes,
                    blockingReason: inventory.blockingReason
                )
            } catch {
                return PlannedAction(
                    actionID: action.id, operation: action.operation,
                    fileTargets: [], guardTargets: [], observations: [], notes: [],
                    blockingReason: "Could not inventory the Trash: \(error.localizedDescription)"
                )
            }
        }

        return PlannedAction(
            actionID: action.id, operation: action.operation,
            fileTargets: [], guardTargets: guards,
            observations: [], notes: [], blockingReason: nil
        )
    }

    private func recoveryPurgePlan(_ action: MaintenanceAction) -> PlannedAction {
        guard fileManager.fileExists(atPath: recoveryRoot.path) else {
            return PlannedAction(
                actionID: action.id, operation: action.operation,
                fileTargets: [], guardTargets: [], observations: [],
                notes: ["Serein Recovery is currently empty."], blockingReason: nil
            )
        }
        do {
            try rejectSymbolicLink(recoveryRoot)
            let snapshot = try fingerprint(recoveryRoot)
            let target = PlannedFileTarget(
                id: UUID(), actionID: action.id,
                rule: PathRule(recoveryRoot.path, scope: .item, label: "Serein Recovery"),
                path: recoveryRoot.path, displayPath: displayPath(recoveryRoot), fingerprint: snapshot
            )
            return PlannedAction(
                actionID: action.id, operation: action.operation,
                fileTargets: [], guardTargets: [target],
                observations: [PlanObservation(
                    id: UUID(), path: recoveryRoot.path,
                    displayPath: displayPath(recoveryRoot), bytes: snapshot.bytes
                )], notes: [], blockingReason: nil
            )
        } catch {
            return PlannedAction(
                actionID: action.id, operation: action.operation,
                fileTargets: [], guardTargets: [], observations: [], notes: [],
                blockingReason: "Recovery could not be inventoried safely: \(error.localizedDescription)"
            )
        }
    }

    private func trashInventory(actionID: String) throws -> (
        guards: [PlannedFileTarget], observations: [PlanObservation], notes: [String], blockingReason: String?
    ) {
        let discovery = currentTrashRoots()
        let roots = discovery.roots
        var guards: [PlannedFileTarget] = []
        var observations: [PlanObservation] = []
        var notes: [String] = []
        var failures: [String] = discovery.failures

        for root in roots {
            do {
                try rejectSymbolicLink(root)
                let rootSnapshot = try fingerprint(root)
                guards.append(PlannedFileTarget(
                    id: UUID(), actionID: actionID,
                    rule: PathRule(root.path, scope: .item, label: "Trash inventory guard"),
                    path: root.path, displayPath: displayPath(root), fingerprint: rootSnapshot
                ))
                for child in try candidates(for: root, scope: .contents) {
                    do {
                        let childSnapshot = try fingerprint(child)
                        observations.append(PlanObservation(
                            id: UUID(), path: child.path,
                            displayPath: displayPath(child), bytes: childSnapshot.bytes
                        ))
                    } catch {
                        failures.append("\(displayPath(child)): \(error.localizedDescription)")
                    }
                }
            } catch {
                failures.append("\(displayPath(root)): \(error.localizedDescription)")
            }
        }

        if roots.isEmpty { notes.append("Finder Trash is currently empty on the mounted volumes Serein can inspect.") }
        let blocking = failures.isEmpty
            ? nil
            : "Trash inventory is incomplete; Serein will not empty it: \(failures.joined(separator: " · "))"
        return (
            guards.sorted { $0.path < $1.path },
            observations.sorted { $0.displayPath < $1.displayPath },
            notes,
            blocking
        )
    }

    private func currentTrashRoots() -> (roots: [URL], failures: [String]) {
        var roots: [URL] = []
        var failures: [String] = []
        let homeTrash = resolver.homeURL.appendingPathComponent(".Trash", isDirectory: true)
        inspectTrashCandidate(homeTrash, roots: &roots, failures: &failures)

        let keys: [URLResourceKey] = [.volumeIsReadOnlyKey]
        let volumes = fileManager.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: []
        ) ?? []
        for volume in volumes where volume.path != "/" {
            let candidate = volume
                .appendingPathComponent(".Trashes", isDirectory: true)
                .appendingPathComponent(String(getuid()), isDirectory: true)
            inspectTrashCandidate(candidate, roots: &roots, failures: &failures)
        }
        let unique = Array(Dictionary(
            grouping: roots,
            by: { $0.standardizedFileURL.path }
        ).values.compactMap(\.first))
        return (unique, failures)
    }

    private func inspectTrashCandidate(
        _ candidate: URL,
        roots: inout [URL],
        failures: inout [String]
    ) {
        do {
            let values = try candidate.resourceValues(forKeys: [.isDirectoryKey])
            if values.isDirectory == true { roots.append(candidate) }
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
            return
        } catch {
            failures.append("Could not determine Trash state at \(displayPath(candidate)): \(error.localizedDescription)")
        }
    }

    private func candidates(for root: URL, scope: PathScope) throws -> [URL] {
        if scope == .item { return [root.standardizedFileURL] }
        return try fileManager.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isSymbolicLinkKey],
            options: []
        ).map(\.standardizedFileURL)
    }

    private func rejectSymbolicLink(_ url: URL) throws {
        let values = try url.resourceValues(forKeys: [.isSymbolicLinkKey])
        guard values.isSymbolicLink != true else { throw SereinError.unsafePath(url.path) }
    }

    private func fingerprint(_ inputURL: URL) throws -> ResourceFingerprint {
        let root = inputURL.standardizedFileURL
        let keys: Set<URLResourceKey> = [
            .isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey,
            .fileSizeKey, .contentModificationDateKey,
            .fileResourceIdentifierKey, .volumeIdentifierKey
        ]
        let rootValues = try root.resourceValues(forKeys: keys)
        guard rootValues.isSymbolicLink != true,
              let fileIdentifier = rootValues.fileResourceIdentifier,
              let volumeIdentifier = rootValues.volumeIdentifier,
              let rootDate = rootValues.contentModificationDate else {
            throw SereinError.stalePlan
        }

        var hasher = SHA256()
        var entryCount = 0
        var bytes: Int64 = 0
        var newestDate = rootDate
        var traversalError: Error?

        func record(_ url: URL, values: URLResourceValues) {
            entryCount += 1
            let size = values.isRegularFile == true ? Int64(values.fileSize ?? 0) : 0
            bytes += size
            if let date = values.contentModificationDate {
                newestDate = max(newestDate, date)
            } else {
                newestDate = Date()
            }
            let relative = url.path.hasPrefix(root.path + "/")
                ? String(url.path.dropFirst(root.path.count + 1))
                : "."
            let row = [
                relative,
                values.isSymbolicLink == true ? "link" : (values.isDirectory == true ? "directory" : "file"),
                String(size),
                values.contentModificationDate.map { String($0.timeIntervalSince1970) } ?? "missing-date",
                values.fileResourceIdentifier.map { String(describing: $0) } ?? "missing-file-id",
                values.volumeIdentifier.map { String(describing: $0) } ?? "missing-volume-id"
            ].joined(separator: "|") + "\n"
            hasher.update(data: Data(row.utf8))
        }

        record(root, values: rootValues)
        if rootValues.isDirectory == true {
            guard let enumerator = fileManager.enumerator(
               at: root,
               includingPropertiesForKeys: Array(keys),
               options: [],
               errorHandler: { _, error in
                   traversalError = error
                   return false
               }
            ) else {
                throw SereinError.planBlocked("Could not enumerate \(displayPath(root)).")
            }
            for case let url as URL in enumerator {
                let values = try url.resourceValues(forKeys: keys)
                record(url, values: values)
                if values.isSymbolicLink == true { enumerator.skipDescendants() }
            }
        }
        if let traversalError { throw traversalError }

        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        return ResourceFingerprint(
            fileIdentifier: String(describing: fileIdentifier),
            volumeIdentifier: String(describing: volumeIdentifier),
            modificationDate: rootDate,
            newestTreeModificationDate: newestDate,
            entryCount: entryCount,
            bytes: bytes,
            metadataDigest: digest
        )
    }

    private func displayPath(_ url: URL) -> String {
        let path = url.standardizedFileURL.path
        let home = resolver.homeURL.standardizedFileURL.path
        let temporary = resolver.temporaryURL.standardizedFileURL.path
        if path == home { return "~" }
        if path.hasPrefix(home + "/") { return "~" + String(path.dropFirst(home.count)) }
        if path == temporary { return "$TMPDIR" }
        if path.hasPrefix(temporary + "/") {
            return "$TMPDIR" + String(path.dropFirst(temporary.count))
        }
        return path
    }
}
