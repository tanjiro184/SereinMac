import Foundation
import Testing
@testable import SereinApp

@Suite("Recovery engine")
struct RecoveryEngineTests {
    @Test func dryRunThenMoveAndRestore() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("serein-tests-\(UUID().uuidString)")
        let home = root.appendingPathComponent("home")
        let temporary = root.appendingPathComponent("tmp")
        let cache = home.appendingPathComponent("Library/Caches/com.example.fixture")
        let fixture = cache.appendingPathComponent("cache.bin")
        let recovery = home.appendingPathComponent("Library/Application Support/Serein/Recovery")
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
        try Data(repeating: 0x5A, count: 4_096).write(to: fixture)

        let resolver = PathResolver(homeURL: home, temporaryURL: temporary)
        let executor = ActionExecutor(resolver: resolver, recoveryRoot: recovery)
        let action = MaintenanceAction(
            id: "test.fixture", title: "Fixture", subtitle: "Fixture", details: "Fixture",
            category: .system, icon: "testtube.2",
            scanRules: [PathRule("~/Library/Caches/com.example.fixture", label: "Fixture cache")],
            operation: .recoverableCleanup
        )
        let plan = FileTargetPlanner(resolver: resolver, recoveryRoot: recovery).makePlan(for: [action])

        let simulation = try await executor.execute(
            plan: plan, actions: [action], dryRun: true,
            authorization: nil, criticalActionsEnabled: false
        )
        #expect(simulation.plannedBytes == 4_096)
        #expect(FileManager.default.fileExists(atPath: fixture.path))
        #expect(simulation.manifestPath == nil)

        let outcome = try await executor.execute(
            plan: plan, actions: [action], dryRun: false,
            authorization: nil, criticalActionsEnabled: false
        )
        #expect(outcome.movedItems == 1)
        #expect(!FileManager.default.fileExists(atPath: fixture.path))
        let manifest = try #require(outcome.manifestPath)

        let restored = try await executor.restore(manifestPath: manifest)
        #expect(restored == 1)
        #expect(FileManager.default.fileExists(atPath: fixture.path))

        try? FileManager.default.removeItem(at: root)
    }

    @Test func rejectsManifestOutsideRecoveryVault() async throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent("serein-tests-\(UUID().uuidString)")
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
        var rejected = false
        do {
            _ = try await executor.restore(manifestPath: outsideManifest.path)
        } catch let error as SereinError {
            if case .unsafePath = error { rejected = true }
        }
        #expect(rejected)
    }
}
