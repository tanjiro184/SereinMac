import Foundation
import Testing
@testable import SereinApp

@Suite("Safety policy")
struct SafetyPolicyTests {
    @Test func rejectsBroadAndRecoveryPaths() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let home = root.appendingPathComponent("home")
        let temporary = root.appendingPathComponent("tmp")
        let recovery = home.appendingPathComponent("Library/Application Support/Serein/Recovery")
        let policy = SafetyPolicy()

        #expect(throws: (any Error).self) {
            try policy.validateResolvedPath(home, homeURL: home, temporaryURL: temporary, recoveryURL: recovery)
        }
        #expect(throws: (any Error).self) {
            try policy.validateResolvedPath(home.appendingPathComponent("Library"), homeURL: home, temporaryURL: temporary, recoveryURL: recovery)
        }
        #expect(throws: (any Error).self) {
            try policy.validateResolvedPath(recovery.appendingPathComponent("run/file"), homeURL: home, temporaryURL: temporary, recoveryURL: recovery)
        }
        try policy.validateResolvedPath(home.appendingPathComponent("Library/Caches/test/file"), homeURL: home, temporaryURL: temporary, recoveryURL: recovery)
    }

    @Test func criticalActionRequiresEnablementAndExactPhrase() throws {
        let critical = try #require(ActionCatalog.critical.first)
        let wrong = SafetyAuthorization(maximumRisk: .critical, confirmationPhrase: "wrong", acknowledged: true, issuedAt: Date())
        let correct = SafetyAuthorization(
            maximumRisk: .critical,
            confirmationPhrase: SafetyPolicy.criticalPhrase(for: critical),
            acknowledged: true,
            issuedAt: Date()
        )
        let policy = SafetyPolicy()

        #expect(throws: (any Error).self) {
            try policy.validate(actions: [critical], authorization: nil, criticalActionsEnabled: true)
        }
        #expect(throws: (any Error).self) {
            try policy.validate(actions: [critical], authorization: wrong, criticalActionsEnabled: true)
        }
        #expect(throws: (any Error).self) {
            try policy.validate(actions: [critical], authorization: correct, criticalActionsEnabled: false)
        }
        try policy.validate(actions: [critical], authorization: correct, criticalActionsEnabled: true)
    }
}
