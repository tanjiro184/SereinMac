import Testing
@testable import SereinApp

@Suite("Action catalog contract")
struct ActionCatalogTests {
    @Test func catalogHasLockedRiskCounts() {
        #expect(ActionCatalog.all.count == 100)
        #expect(ActionCatalog.all.filter { $0.risk == .standard }.count == 88)
        #expect(ActionCatalog.all.filter { $0.risk == .sensitive }.count == 10)
        #expect(ActionCatalog.all.filter { $0.risk == .critical }.count == 2)
        #expect(Set(ActionCatalog.all.map(\.id)).count == 100)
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
            for command in action.operation.commandSpecs {
                #expect(forbidden.isDisjoint(with: command.executableCandidates), Comment(rawValue: action.id))
                #expect(
                    command.executableCandidates.allSatisfy { $0.hasPrefix("/") },
                    Comment(rawValue: "Relative executable in \(action.id)")
                )
            }
        }
    }

    @Test func everySettingExposesReachableValues() {
        for action in ActionCatalog.all {
            guard case .preference(let spec) = action.operation else { continue }
            #expect(spec.options.count >= 2, Comment(rawValue: action.id))
            #expect(spec.option(id: spec.fallbackOptionID) != nil, Comment(rawValue: action.id))
            #expect(
                Set(spec.options.map(\.id)).count == spec.options.count,
                Comment(rawValue: "Duplicate value identifiers in \(action.id)")
            )
            for option in spec.options {
                #expect(
                    PreferenceCommandFactory.writeCommand(for: spec, option: option)
                        .executableCandidates == [PreferenceCommandFactory.defaultsPath],
                    Comment(rawValue: action.id)
                )
            }
        }
    }

    @Test func administratorPrivilegeIsNotARiskTier() {
        let privileged = ActionCatalog.all.filter { $0.operation.requiresAdministrator }
        #expect(!privileged.isEmpty)
        #expect(privileged.allSatisfy { $0.risk == .standard })
    }

    @Test func privilegedArgumentsCannotEscapeTheirQuoting() {
        // Un argument hostile doit ressortir littéral, jamais interprété.
        #expect(ActionExecutor.singleQuoted("a'; rm -rf ~ #") == "'a'\\''; rm -rf ~ #'")
        #expect(ActionExecutor.appleScriptEscaped("say \"hi\" \\ now") == "say \\\"hi\\\" \\\\ now")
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
