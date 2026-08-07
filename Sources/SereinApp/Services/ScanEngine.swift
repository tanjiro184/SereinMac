import Foundation

actor ScanEngine {
    private let fileManager: FileManager
    private let resolver: PathResolver
    private let planner: FileTargetPlanner

    init(
        fileManager: FileManager = .default,
        resolver: PathResolver = PathResolver(),
        recoveryRoot: URL? = nil
    ) {
        self.fileManager = fileManager
        self.resolver = resolver
        self.planner = FileTargetPlanner(
            fileManager: fileManager,
            resolver: resolver,
            recoveryRoot: recoveryRoot
        )
    }

    func makeExecutionPlan(
        for actions: [MaintenanceAction],
        preferenceSelections: [String: String] = [:]
    ) -> ExecutionPlan {
        planner.makePlan(for: actions, preferenceSelections: preferenceSelections)
    }

    func scan(_ action: MaintenanceAction) -> ActionScanResult {
        switch action.operation {
        case .inspect(let kind):
            return inspect(actionID: action.id, kind: kind)
        case .recoverableCleanup:
            return scanCleanup(action)
        case .command(let command):
            return commandStatus(actionID: action.id, commands: [command])

        case .commands(let commands):
            return commandStatus(actionID: action.id, commands: commands)

        case .preference(let spec):
            let available = fileManager.isExecutableFile(atPath: PreferenceCommandFactory.defaultsPath)
            let current = currentPreferenceOptionID(for: spec)
            let label = spec.option(id: current)?.label ?? current
            return ActionScanResult(
                actionID: action.id,
                status: available ? .informational : .unavailable,
                fileCount: 0,
                candidateBytes: 0,
                observedBytes: 0,
                summary: available
                    ? "Currently set to “\(label)”."
                    : "The defaults command is unavailable.",
                samplePaths: [],
                scannedAt: Date()
            )
        case .special(.purgeRecoveryVault):
            let recoveryURL = resolver.homeURL
                .appendingPathComponent("Library/Application Support/Serein/Recovery", isDirectory: true)
            let measurement = measure(recoveryURL)
            return ActionScanResult(
                actionID: action.id,
                status: measurement.bytes > 0 ? .ready : .empty,
                fileCount: measurement.files,
                candidateBytes: 0,
                observedBytes: measurement.bytes,
                summary: measurement.bytes > 0 ? "Recovery data is available for permanent purge." : "Recovery vault is empty.",
                samplePaths: measurement.samples,
                scannedAt: Date()
            )
        }
    }

    private func commandStatus(actionID: String, commands: [CommandSpec]) -> ActionScanResult {
        let missing = commands.filter {
            !$0.executableCandidates.contains(where: fileManager.isExecutableFile(atPath:))
        }
        let preview = commands.map(\.preview).joined(separator: " · ")
        let needsAdministrator = commands.contains { $0.privileged }
        let summary: String
        if missing.isEmpty {
            summary = needsAdministrator
                ? "Ready after review — macOS will ask for administrator authorisation: \(preview)"
                : "Ready after review: \(preview)"
        } else {
            summary = "Required command is not installed: "
                + missing.flatMap(\.executableCandidates).joined(separator: ", ")
        }
        return ActionScanResult(
            actionID: actionID,
            status: missing.isEmpty ? .informational : .unavailable,
            fileCount: 0, candidateBytes: 0, observedBytes: 0,
            summary: summary, samplePaths: [], scannedAt: Date()
        )
    }

    /// Lit la valeur réellement en vigueur pour un réglage. `defaults read` sort
    /// en erreur quand la clé n'a jamais été écrite : on retombe alors sur le
    /// comportement par défaut de macOS décrit par le catalogue.
    func currentPreferenceOptionID(for spec: PreferenceSpec) -> String {
        guard fileManager.isExecutableFile(atPath: PreferenceCommandFactory.defaultsPath) else {
            return spec.fallbackOptionID
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: PreferenceCommandFactory.defaultsPath)
        process.arguments = ["read", spec.domain, spec.key]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return spec.fallbackOptionID }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0,
              let raw = String(data: data, encoding: .utf8),
              let match = spec.optionID(matching: raw) else {
            return spec.fallbackOptionID
        }
        return match
    }

    private func scanCleanup(_ action: MaintenanceAction) -> ActionScanResult {
        let planned = planner.makePlan(for: [action]).actions[0]
        let bytes = planned.fileTargets.reduce(Int64(0)) { $0 + $1.bytes }
        let status: ScanStatus
        let summary: String
        if let reason = planned.blockingReason {
            status = action.requiresFullDiskAccess ? .permissionDenied : .failed
            summary = reason
        } else if planned.fileTargets.isEmpty {
            status = .empty
            summary = "Nothing to stage."
        } else {
            status = .ready
            summary = "\(planned.fileTargets.count) exact target\(planned.fileTargets.count == 1 ? "" : "s") can be staged in Recovery."
        }
        return ActionScanResult(
            actionID: action.id,
            status: status,
            fileCount: planned.fileTargets.count,
            candidateBytes: bytes,
            observedBytes: bytes,
            summary: summary,
            samplePaths: Array(planned.fileTargets.prefix(5).map(\.displayPath)),
            scannedAt: Date()
        )
    }

    private func scanPaths(actionID: String, rules: [PathRule]) -> ActionScanResult {
        var totalBytes: Int64 = 0
        var totalFiles = 0
        var samples: [String] = []
        var permissionDenied = false

        for rule in rules {
            guard !Task.isCancelled else { break }
            let url = resolver.resolve(rule.location)
            guard fileManager.fileExists(atPath: url.path) else { continue }
            let measurement = measure(
                url,
                includeRoot: rule.scope == .item,
                minimumAgeDays: rule.minimumAgeDays
            )
            totalBytes += measurement.bytes
            totalFiles += measurement.files
            permissionDenied = permissionDenied || measurement.permissionDenied
            for sample in measurement.samples where samples.count < 5 {
                samples.append(sample)
            }
        }

        let status: ScanStatus
        let summary: String
        if totalBytes > 0 || totalFiles > 0 {
            status = .ready
            summary = "\(totalFiles) item\(totalFiles == 1 ? "" : "s") can be staged in Recovery."
        } else if permissionDenied {
            status = .permissionDenied
            summary = "Some locations require Full Disk Access."
        } else {
            status = .empty
            summary = "Nothing to stage."
        }

        return ActionScanResult(
            actionID: actionID,
            status: status,
            fileCount: totalFiles,
            candidateBytes: totalBytes,
            observedBytes: totalBytes,
            summary: summary,
            samplePaths: samples,
            scannedAt: Date()
        )
    }

    private func measure(
        _ root: URL,
        includeRoot: Bool = true,
        minimumAgeDays: Int? = nil
    ) -> Measurement {
        var measurement = Measurement()
        let cutoff = minimumAgeDays.flatMap {
            Calendar.current.date(byAdding: .day, value: -$0, to: Date())
        }
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: root.path, isDirectory: &isDirectory) else { return measurement }

        if !isDirectory.boolValue {
            if let values = try? root.resourceValues(forKeys: [.isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]),
               values.isSymbolicLink != true,
               cutoff.map({ (values.contentModificationDate ?? .distantFuture) <= $0 }) ?? true {
                measurement.files = 1
                measurement.bytes = Int64(values.fileSize ?? 0)
                measurement.samples = [root.path]
            }
            return measurement
        }

        let keys: Set<URLResourceKey> = [
            .isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey,
            .fileSizeKey, .isReadableKey, .contentModificationDateKey
        ]
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: Array(keys),
            options: [],
            errorHandler: { _, _ in
                measurement.permissionDenied = true
                return true
            }
        ) else {
            measurement.permissionDenied = true
            return measurement
        }

        for case let url as URL in enumerator {
            guard !Task.isCancelled else { break }
            guard let values = try? url.resourceValues(forKeys: keys) else {
                measurement.permissionDenied = true
                continue
            }
            if values.isSymbolicLink == true {
                enumerator.skipDescendants()
                continue
            }
            guard values.isRegularFile == true else { continue }
            guard cutoff.map({ (values.contentModificationDate ?? .distantFuture) <= $0 }) ?? true else { continue }
            measurement.files += 1
            measurement.bytes += Int64(values.fileSize ?? 0)
            if measurement.samples.count < 5 { measurement.samples.append(url.path) }
        }

        if includeRoot, measurement.files == 0, !fileManager.isDeletableFile(atPath: root.path) {
            measurement.permissionDenied = true
        }
        return measurement
    }

    private func inspect(actionID: String, kind: DiagnosticKind) -> ActionScanResult {
        switch kind {
        case .diskCapacity:
            let values = try? resolver.homeURL.resourceValues(forKeys: [
                .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey
            ])
            let total = Int64(values?.volumeTotalCapacity ?? 0)
            let available = values?.volumeAvailableCapacityForImportantUsage ?? 0
            return informational(actionID, bytes: max(0, total - available), summary: "\(ByteCountFormatter.serein.string(fromByteCount: available)) available of \(ByteCountFormatter.serein.string(fromByteCount: total)).")

        case .memoryPressure:
            let physical = Int64(ProcessInfo.processInfo.physicalMemory)
            let pressure = capture("/usr/bin/memory_pressure", arguments: ["-Q"])?
                .split(separator: "\n")
                .last(where: { $0.contains("free percentage") })
                .map(String.init)
            let summary = [
                "\(ByteCountFormatter.serein.string(fromByteCount: physical)) physical memory installed",
                pressure
            ].compactMap { $0 }.joined(separator: " · ") + "."
            return informational(actionID, bytes: physical, summary: summary)

        case .processorLoad:
            var averages = [Double](repeating: 0, count: 3)
            let count = getloadavg(&averages, 3)
            let summary = count > 0
                ? String(format: "Load average: %.2f · %.2f · %.2f across %d logical cores.", averages[0], averages[1], averages[2], ProcessInfo.processInfo.processorCount)
                : "Processor load is currently unavailable."
            return informational(actionID, summary: summary)

        case .batteryHealth:
            let output = capture("/usr/sbin/ioreg", arguments: ["-rc", "AppleSmartBattery"])
            let hasBattery = output?.contains("AppleSmartBattery") == true
            guard hasBattery, let output else {
                return informational(actionID, summary: "No internal battery was reported.")
            }
            let cycles = integerValue(named: "CycleCount", in: output)
            let design = integerValue(named: "DesignCapacity", in: output)
            let maximum = integerValue(named: "AppleRawMaxCapacity", in: output)
            let capacity = design.flatMap { designValue in
                maximum.map { Int((Double($0) / Double(max(1, designValue)) * 100).rounded()) }
            }
            let parts = [
                cycles.map { "\($0) cycles" },
                capacity.map { "estimated maximum capacity \($0)% of design" }
            ].compactMap { $0 }
            return informational(
                actionID,
                summary: parts.isEmpty ? "Battery telemetry is present, but cycle and capacity values were unavailable." : parts.joined(separator: " · ") + "."
            )

        case .startupItems:
            let locations = ["~/Library/LaunchAgents", "/Library/LaunchAgents", "/Library/LaunchDaemons"]
            let definitions = locations.flatMap { location -> [URL] in
                let url = resolver.resolve(location)
                return (try? fileManager.contentsOfDirectory(
                    at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
                )) ?? []
            }
            return ActionScanResult(
                actionID: actionID, status: .informational, fileCount: definitions.count,
                candidateBytes: 0, observedBytes: 0,
                summary: "\(definitions.count) launch agent or daemon definition\(definitions.count == 1 ? "" : "s") found; none were changed.",
                samplePaths: Array(definitions.prefix(5).map(\.path)), scannedAt: Date()
            )

        case .loginItems:
            let url = resolver.resolve("~/Library/Application Support/com.apple.backgroundtaskmanagementagent")
            let count = (try? fileManager.contentsOfDirectory(atPath: url.path).count) ?? 0
            return informational(actionID, summary: count > 0 ? "Background-item metadata is present and ready for review." : "No legacy background-item metadata was found.")

        case .largeFiles:
            let roots = [resolver.resolve("~/Downloads"), resolver.resolve("~/Documents"), resolver.resolve("~/Movies")]
            let threshold: Int64 = 500 * 1_024 * 1_024
            let findings = findFiles(in: roots, olderThan: nil, largerThan: threshold, limit: 200)
            let bytes = findings.reduce(Int64(0)) { $0 + $1.bytes }
            return ActionScanResult(
                actionID: actionID, status: .informational, fileCount: findings.count,
                candidateBytes: 0,
                observedBytes: bytes,
                summary: "\(findings.count) file\(findings.count == 1 ? "" : "s") larger than 500 MB found for review.",
                samplePaths: Array(findings.prefix(5).map(\.url.path)), scannedAt: Date()
            )

        case .oldDownloads:
            let cutoff = Calendar.current.date(byAdding: .month, value: -6, to: Date())
            let findings = findFiles(in: [resolver.resolve("~/Downloads")], olderThan: cutoff, largerThan: nil, limit: 300)
            let bytes = findings.reduce(Int64(0)) { $0 + $1.bytes }
            return ActionScanResult(
                actionID: actionID, status: .informational, fileCount: findings.count,
                candidateBytes: 0,
                observedBytes: bytes,
                summary: "\(findings.count) download\(findings.count == 1 ? "" : "s") older than six months found for review.",
                samplePaths: Array(findings.prefix(5).map(\.url.path)), scannedAt: Date()
            )
        }
    }

    private func informational(_ actionID: String, bytes: Int64 = 0, summary: String) -> ActionScanResult {
        ActionScanResult(
            actionID: actionID, status: .informational, fileCount: 0,
            candidateBytes: 0, observedBytes: bytes,
            summary: summary, samplePaths: [], scannedAt: Date()
        )
    }

    private func findFiles(
        in roots: [URL], olderThan cutoff: Date?, largerThan threshold: Int64?, limit: Int
    ) -> [(url: URL, bytes: Int64)] {
        var findings: [(URL, Int64)] = []
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]
        for root in roots where findings.count < limit {
            guard let enumerator = fileManager.enumerator(
                at: root, includingPropertiesForKeys: Array(keys),
                options: [.skipsPackageDescendants, .skipsHiddenFiles]
            ) else { continue }
            for case let url as URL in enumerator {
                guard findings.count < limit, !Task.isCancelled else { break }
                guard let values = try? url.resourceValues(forKeys: keys),
                      values.isRegularFile == true, values.isSymbolicLink != true else { continue }
                let bytes = Int64(values.fileSize ?? 0)
                let oldEnough = cutoff.map { (values.contentModificationDate ?? .distantFuture) < $0 } ?? true
                let largeEnough = threshold.map { bytes >= $0 } ?? true
                if oldEnough && largeEnough { findings.append((url, bytes)) }
            }
        }
        return findings.sorted { $0.1 > $1.1 }
    }

    private func capture(_ executable: String, arguments: [String]) -> String? {
        guard fileManager.isExecutableFile(atPath: executable) else { return nil }
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }

    private func integerValue(named key: String, in text: String) -> Int? {
        let escaped = NSRegularExpression.escapedPattern(for: key)
        let pattern = "\\\"\(escaped)\\\"\\s*=\\s*(\\d+)"
        guard let expression = try? NSRegularExpression(pattern: pattern),
              let match = expression.firstMatch(
                  in: text,
                  range: NSRange(text.startIndex..<text.endIndex, in: text)
              ),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return Int(text[range])
    }

    private struct Measurement {
        var files = 0
        var bytes: Int64 = 0
        var samples: [String] = []
        var permissionDenied = false
    }
}

extension ByteCountFormatter {
    static let serein: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB, .useTB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter
    }()
}
