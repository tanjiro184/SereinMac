#if SELF_TEST
import Darwin
import Foundation

@main
struct SereinSelfTestMain {
    static func main() async {
        var failures: [String] = []

        let groupedIDs = Dictionary(grouping: ActionCatalog.all.map(\.id), by: { $0 })
        let duplicateIDs = groupedIDs.filter { $0.value.count > 1 }.keys.sorted()
        print("Catalog inventory: \(ActionCatalog.standard.count) standard, \(ActionCatalog.sensitive.count) sensitive, \(ActionCatalog.critical.count) critical, \(ActionCatalog.all.count) total")
        if !duplicateIDs.isEmpty { print("Duplicate identifiers: \(duplicateIDs.joined(separator: ", "))") }

        check(ActionCatalog.all.count == 100, "catalog contains 100 actions", failures: &failures)
        check(ActionCatalog.standard.count == 88, "catalog contains 88 standard actions", failures: &failures)
        check(ActionCatalog.sensitive.count == 10, "catalog contains 10 sensitive actions", failures: &failures)
        check(ActionCatalog.critical.count == 2, "catalog contains 2 critical actions", failures: &failures)
        check(Set(ActionCatalog.all.map(\.id)).count == 100, "all action identifiers are unique", failures: &failures)
        check(ActionCatalog.all.filter { $0.risk != .standard }.allSatisfy { !$0.defaultSelected }, "elevated actions are never preselected", failures: &failures)
        check(ActionCatalog.critical.allSatisfy { !$0.reversible }, "critical actions are marked irreversible", failures: &failures)

        // `commandSpecs` couvre désormais les trois formes : commande unique,
        // séquence, et les commandes dérivées d'un réglage.
        let forbiddenShells = Set(["/bin/sh", "/bin/bash", "/bin/zsh", "/usr/bin/env"])
        let commandSpecs = ActionCatalog.all.flatMap { $0.operation.commandSpecs }
        check(commandSpecs.allSatisfy { forbiddenShells.isDisjoint(with: $0.executableCandidates) }, "no generic shell command is configured", failures: &failures)
        check(
            commandSpecs.allSatisfy { $0.executableCandidates.allSatisfy { $0.hasPrefix("/") } },
            "every command executable is an absolute path",
            failures: &failures
        )

        // Réglages système : toute option doit être atteignable, et la valeur de
        // repli doit exister — sans quoi un interrupteur afficherait un état qui
        // ne correspond à aucune valeur applicable.
        let preferenceSpecs = ActionCatalog.all.compactMap { action -> PreferenceSpec? in
            if case .preference(let spec) = action.operation { return spec }
            return nil
        }
        check(preferenceSpecs.count == 30, "catalog exposes 30 system settings", failures: &failures)
        check(preferenceSpecs.allSatisfy { $0.options.count >= 2 }, "every setting offers at least two values", failures: &failures)
        check(
            preferenceSpecs.allSatisfy { $0.option(id: $0.fallbackOptionID) != nil },
            "every setting has a reachable fallback value",
            failures: &failures
        )
        check(
            preferenceSpecs.allSatisfy { Set($0.options.map(\.id)).count == $0.options.count },
            "setting values have unique identifiers",
            failures: &failures
        )
        check(
            preferenceSpecs.allSatisfy { spec in
                spec.options.allSatisfy { option in
                    PreferenceCommandFactory.writeCommand(for: spec, option: option)
                        .executableCandidates == [PreferenceCommandFactory.defaultsPath]
                }
            },
            "settings are written only through /usr/bin/defaults",
            failures: &failures
        )

        // Élévation de privilèges : le vecteur d'arguments est mis entre
        // apostrophes avant d'atteindre `do shell script`, donc aucune valeur du
        // catalogue ne peut s'échapper de son argument.
        let hostile = "a'; rm -rf ~ #"
        let quoted = ActionExecutor.singleQuoted(hostile)
        check(quoted == "'a'\\''; rm -rf ~ #'", "argument quoting neutralises embedded quotes", failures: &failures)
        check(
            ActionExecutor.appleScriptEscaped("say \"hi\" \\ now") == "say \\\"hi\\\" \\\\ now",
            "AppleScript escaping doubles backslashes and quotes",
            failures: &failures
        )
        let privilegedSpecs = commandSpecs.filter(\.privileged)
        check(
            privilegedSpecs.allSatisfy { forbiddenShells.isDisjoint(with: $0.executableCandidates) },
            "privileged commands never target a generic shell",
            failures: &failures
        )
        check(
            ActionCatalog.all.filter { $0.operation.requiresAdministrator }.allSatisfy { $0.risk == .standard },
            "administrator privilege is a permission, not a risk tier",
            failures: &failures
        )

        do {
            try testPathPolicy()
            reportPass("path policy rejects broad and recovery roots")
        } catch {
            failures.append("path policy: \(error.localizedDescription)")
        }

        do {
            try testCriticalIsolation()
            reportPass("critical actions are isolated from mixed batches")
        } catch {
            failures.append("critical isolation: \(error.localizedDescription)")
        }

        do {
            try await testRecoveryRoundTrip()
            reportPass("simulation, recovery move, manifest, and restore round-trip")
        } catch {
            failures.append("recovery round-trip: \(error.localizedDescription)")
        }

        do {
            try testAgeRuleProtectsRecentDescendant()
            reportPass("age rules reject a folder containing newer descendants")
        } catch {
            failures.append("age-rule planning: \(error.localizedDescription)")
        }

        do {
            try await testChangedTargetIsRejected()
            reportPass("execution rejects a target changed after plan review")
        } catch {
            failures.append("plan revalidation: \(error.localizedDescription)")
        }

        do {
            try await testJournalSurvivesLaterCommandFailure()
            reportPass("write-ahead recovery journal survives a later command failure")
        } catch {
            failures.append("write-ahead journal: \(error.localizedDescription)")
        }

        do {
            try await testUntrustedManifestRejected()
            reportPass("restore rejects manifests outside the recovery vault")
        } catch {
            failures.append("untrusted manifest policy: \(error.localizedDescription)")
        }

        if failures.isEmpty {
            print("\nSerein self-check passed: all safety and recovery contracts are green.")
            exit(EXIT_SUCCESS)
        }

        print("\nSerein self-check failed (\(failures.count)):")
        for failure in failures { print("  - \(failure)") }
        exit(EXIT_FAILURE)
    }

    private static func testPathPolicy() throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("serein-policy-\(UUID().uuidString)")
        let home = base.appendingPathComponent("home")
        let temporary = base.appendingPathComponent("tmp")
        let recovery = home.appendingPathComponent("Library/Application Support/Serein/Recovery")
        let policy = SafetyPolicy()

        guard throwsError({ try policy.validateResolvedPath(home, homeURL: home, temporaryURL: temporary, recoveryURL: recovery) }) else {
            throw SelfTestError.expectation("home root was accepted")
        }
        guard throwsError({ try policy.validateResolvedPath(home.appendingPathComponent("Library"), homeURL: home, temporaryURL: temporary, recoveryURL: recovery) }) else {
            throw SelfTestError.expectation("Library root was accepted")
        }
        guard throwsError({ try policy.validateResolvedPath(recovery.appendingPathComponent("run/file"), homeURL: home, temporaryURL: temporary, recoveryURL: recovery) }) else {
            throw SelfTestError.expectation("recovery descendant was accepted")
        }
        try policy.validateResolvedPath(
            home.appendingPathComponent("Library/Caches/test/file"),
            homeURL: home,
            temporaryURL: temporary,
            recoveryURL: recovery
        )
    }

    private static func testRecoveryRoundTrip() async throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent("serein-engine-\(UUID().uuidString)")
        let home = root.appendingPathComponent("home")
        let temporary = root.appendingPathComponent("tmp")
        let cache = home.appendingPathComponent("Library/Caches/com.example.fixture")
        let fixture = cache.appendingPathComponent("cache.bin")
        let recovery = home.appendingPathComponent("Library/Application Support/Serein/Recovery")
        try fileManager.createDirectory(at: cache, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: temporary, withIntermediateDirectories: true)
        try Data(repeating: 0x5A, count: 4_096).write(to: fixture)
        defer { try? fileManager.removeItem(at: root) }

        let resolver = PathResolver(homeURL: home, temporaryURL: temporary)
        let executor = ActionExecutor(resolver: resolver, recoveryRoot: recovery)
        let action = MaintenanceAction(
            id: "self-test.fixture", title: "Fixture", subtitle: "Fixture", details: "Fixture",
            category: .system, icon: "testtube.2",
            scanRules: [PathRule("~/Library/Caches/com.example.fixture", label: "Fixture")],
            operation: .recoverableCleanup
        )
        let plan = FileTargetPlanner(resolver: resolver, recoveryRoot: recovery).makePlan(for: [action])

        let simulation = try await executor.execute(
            plan: plan, actions: [action], dryRun: true,
            authorization: nil, criticalActionsEnabled: false
        )
        guard simulation.plannedBytes == 4_096,
              fileManager.fileExists(atPath: fixture.path),
              simulation.manifestPath == nil else {
            throw SelfTestError.expectation("simulation mutated the fixture or measured the wrong size")
        }

        let outcome = try await executor.execute(
            plan: plan, actions: [action], dryRun: false,
            authorization: nil, criticalActionsEnabled: false
        )
        guard outcome.movedItems == 1,
              !fileManager.fileExists(atPath: fixture.path),
              let manifest = outcome.manifestPath else {
            throw SelfTestError.expectation("recoverable execution did not create a manifest")
        }

        let restored = try await executor.restore(manifestPath: manifest)
        guard restored == 1, fileManager.fileExists(atPath: fixture.path) else {
            throw SelfTestError.expectation("restore did not return the fixture")
        }

        let manifestData = try Data(contentsOf: URL(fileURLWithPath: manifest))
        let journal = try JSONDecoder.serein.decode(RecoveryManifest.self, from: manifestData)
        guard journal.state == .committed, journal.planID == plan.id else {
            throw SelfTestError.expectation("recovery journal was not committed against the reviewed plan")
        }
    }

    private static func testAgeRuleProtectsRecentDescendant() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent("serein-age-\(UUID().uuidString)")
        let home = root.appendingPathComponent("home")
        let temporary = root.appendingPathComponent("tmp")
        let logRoot = home.appendingPathComponent("Library/Logs")
        let appLogs = logRoot.appendingPathComponent("Example")
        let recentFile = appLogs.appendingPathComponent("current.log")
        try fileManager.createDirectory(at: appLogs, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: temporary, withIntermediateDirectories: true)
        try Data("recent".utf8).write(to: recentFile)
        let oldDate = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? .distantPast
        try fileManager.setAttributes([.modificationDate: oldDate], ofItemAtPath: appLogs.path)
        defer { try? fileManager.removeItem(at: root) }

        let action = MaintenanceAction(
            id: "self-test.age", title: "Age", subtitle: "Age", details: "Age",
            category: .system, icon: "clock",
            scanRules: [PathRule("~/Library/Logs", label: "Logs", minimumAgeDays: 7)],
            operation: .recoverableCleanup
        )
        let plan = FileTargetPlanner(
            resolver: PathResolver(homeURL: home, temporaryURL: temporary),
            recoveryRoot: home.appendingPathComponent("Library/Application Support/Serein/Recovery")
        ).makePlan(for: [action])
        guard plan.fileTargetCount == 0 else {
            throw SelfTestError.expectation("a directory containing a recent file entered the plan")
        }
    }

    private static func testChangedTargetIsRejected() async throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent("serein-stale-\(UUID().uuidString)")
        let home = root.appendingPathComponent("home")
        let temporary = root.appendingPathComponent("tmp")
        let cache = home.appendingPathComponent("Library/Caches/fixture")
        let fixture = cache.appendingPathComponent("cache.bin")
        let recovery = home.appendingPathComponent("Library/Application Support/Serein/Recovery")
        try fileManager.createDirectory(at: cache, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: temporary, withIntermediateDirectories: true)
        try Data("before".utf8).write(to: fixture)
        defer { try? fileManager.removeItem(at: root) }

        let resolver = PathResolver(homeURL: home, temporaryURL: temporary)
        let action = MaintenanceAction(
            id: "self-test.stale", title: "Stale", subtitle: "Stale", details: "Stale",
            category: .system, icon: "fingerprint",
            scanRules: [PathRule("~/Library/Caches/fixture", scope: .item, label: "Fixture")],
            operation: .recoverableCleanup
        )
        let plan = FileTargetPlanner(resolver: resolver, recoveryRoot: recovery).makePlan(for: [action])
        try Data("changed after review".utf8).write(to: fixture)
        let outcome = try await ActionExecutor(resolver: resolver, recoveryRoot: recovery).execute(
            plan: plan, actions: [action], dryRun: false,
            authorization: nil, criticalActionsEnabled: false
        )
        guard outcome.movedItems == 0, outcome.failedOperations == 1,
              fileManager.fileExists(atPath: fixture.path) else {
            throw SelfTestError.expectation("a changed target was moved")
        }
    }

    private static func testJournalSurvivesLaterCommandFailure() async throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent("serein-wal-\(UUID().uuidString)")
        let home = root.appendingPathComponent("home")
        let temporary = root.appendingPathComponent("tmp")
        let cache = home.appendingPathComponent("Library/Caches/fixture")
        let fixture = cache.appendingPathComponent("cache.bin")
        let recovery = home.appendingPathComponent("Library/Application Support/Serein/Recovery")
        try fileManager.createDirectory(at: cache, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: temporary, withIntermediateDirectories: true)
        try Data("journal".utf8).write(to: fixture)
        defer { try? fileManager.removeItem(at: root) }

        let recoverable = MaintenanceAction(
            id: "self-test.journal", title: "Journal", subtitle: "Journal", details: "Journal",
            category: .system, icon: "archivebox",
            scanRules: [PathRule("~/Library/Caches/fixture", scope: .item, label: "Fixture")],
            operation: .recoverableCleanup
        )
        let failingCommand = MaintenanceAction(
            id: "self-test.false", title: "Expected failure", subtitle: "Expected", details: "Expected",
            category: .development, risk: .sensitive, icon: "xmark",
            operation: .command(CommandSpec(["/usr/bin/false"], arguments: [], preview: "false")),
            reversible: false
        )
        let actions = [recoverable, failingCommand]
        let resolver = PathResolver(homeURL: home, temporaryURL: temporary)
        let plan = FileTargetPlanner(resolver: resolver, recoveryRoot: recovery).makePlan(for: actions)
        let authorization = SafetyAuthorization(
            maximumRisk: .sensitive, confirmationPhrase: "", acknowledged: true, issuedAt: Date()
        )
        let executor = ActionExecutor(resolver: resolver, recoveryRoot: recovery)
        let outcome = try await executor.execute(
            plan: plan, actions: actions, dryRun: false,
            authorization: authorization, criticalActionsEnabled: false
        )
        guard outcome.movedItems == 1, outcome.failedOperations == 1,
              let manifestPath = outcome.manifestPath,
              fileManager.fileExists(atPath: manifestPath) else {
            throw SelfTestError.expectation("the recovery journal was lost after a command failure")
        }
        let restored = try await executor.restore(manifestPath: manifestPath)
        guard restored == 1, fileManager.fileExists(atPath: fixture.path) else {
            throw SelfTestError.expectation("the write-ahead journal could not restore the moved file")
        }
    }

    private static func testCriticalIsolation() throws {
        let standard = ActionCatalog.standard[0]
        let critical = ActionCatalog.critical[0]
        let plan = ExecutionPlan(
            id: UUID(), createdAt: Date(),
            actions: [standard, critical].map {
                PlannedAction(
                    actionID: $0.id, operation: $0.operation,
                    fileTargets: [], guardTargets: [], observations: [], notes: [], blockingReason: nil
                )
            }
        )
        do {
            try SafetyPolicy().validatePlan(plan, actions: [standard, critical])
            throw SelfTestError.expectation("a mixed critical batch was accepted")
        } catch let error as SereinError {
            guard case .criticalActionMustBeStandalone = error else { throw error }
        }
    }

    private static func testUntrustedManifestRejected() async throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent("serein-untrusted-\(UUID().uuidString)")
        let home = root.appendingPathComponent("home")
        let temporary = root.appendingPathComponent("tmp")
        let recovery = home.appendingPathComponent("Library/Application Support/Serein/Recovery")
        let outsideManifest = root.appendingPathComponent("manifest.json")
        try fileManager.createDirectory(at: recovery, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: temporary, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: outsideManifest)
        defer { try? fileManager.removeItem(at: root) }

        let executor = ActionExecutor(
            resolver: PathResolver(homeURL: home, temporaryURL: temporary),
            recoveryRoot: recovery
        )
        do {
            _ = try await executor.restore(manifestPath: outsideManifest.path)
            throw SelfTestError.expectation("an external manifest was accepted")
        } catch let error as SereinError {
            guard case .unsafePath = error else { throw error }
        }
    }

    private static func check(_ condition: Bool, _ message: String, failures: inout [String]) {
        if condition {
            reportPass(message)
        } else {
            failures.append(message)
            print("FAIL  \(message)")
        }
    }

    private static func reportPass(_ message: String) {
        print("PASS  \(message)")
    }

    private static func throwsError(_ operation: () throws -> Void) -> Bool {
        do {
            try operation()
            return false
        } catch {
            return true
        }
    }
}

private enum SelfTestError: LocalizedError {
    case expectation(String)

    var errorDescription: String? {
        switch self {
        case .expectation(let message): message
        }
    }
}
#endif
