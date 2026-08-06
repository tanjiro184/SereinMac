import Testing
@testable import SereinApp

@Suite("Action catalog contract")
struct ActionCatalogTests {
    @Test func catalogHasLockedRiskCounts() {
        #expect(ActionCatalog.all.count == 62)
        #expect(ActionCatalog.all.filter { $0.risk == .standard }.count == 50)
        #expect(ActionCatalog.all.filter { $0.risk == .sensitive }.count == 10)
        #expect(ActionCatalog.all.filter { $0.risk == .critical }.count == 2)
        #expect(Set(ActionCatalog.all.map(\.id)).count == 62)
    }

    @Test func sensitiveAndCriticalActionsAreNeverSelectedByDefault() {
        let elevated = ActionCatalog.all.filter { $0.risk != .standard }
        #expect(elevated.allSatisfy { !$0.defaultSelected })
    }

    @Test func criticalActionsDeclareIrreversibility() {
        #expect(ActionCatalog.critical.allSatisfy { !$0.reversible })
    }

    @Test func noActionUsesGenericShellExecution() {
        let forbidden = Set(["/bin/sh", "/bin/bash", "/bin/zsh", "/usr/bin/env"])
        for action in ActionCatalog.all {
            guard case .command(let command) = action.operation else { continue }
            #expect(forbidden.isDisjoint(with: command.executableCandidates), Comment(rawValue: action.id))
        }
    }

    @Test func standardCleanupRootsStayInUserSpace() {
        let actions = ActionCatalog.standard.filter {
            if case .recoverableCleanup = $0.operation { return true }
            return false
        }
        for action in actions {
            for rule in action.scanRules {
                #expect(
                    rule.location.hasPrefix("~/") || rule.location.hasPrefix("$TMPDIR"),
                    Comment(rawValue: "Unexpected standard path in \(action.id): \(rule.location)")
                )
            }
        }
    }
}
