import Foundation

struct SafetyPolicy {
    static let authorizationLifetime: TimeInterval = 90
    static let planLifetime: TimeInterval = 300

    static func criticalPhrase(for action: MaintenanceAction?) -> String {
        switch action?.id {
        case "critical.empty-trash": "EMPTY TRASH PERMANENTLY"
        case "critical.purge-recovery": "PURGE SEREIN RECOVERY"
        default: "ERASE PERMANENTLY"
        }
    }

    func validatePlan(_ plan: ExecutionPlan, actions: [MaintenanceAction]) throws {
        guard plan.actionIDs == actions.map(\.id) else { throw SereinError.planMismatch }
        for (planned, action) in zip(plan.actions, actions) {
            guard planned.actionID == action.id,
                  planned.operation == action.operation,
                  planned.fileTargets.allSatisfy({
                      $0.actionID == action.id && action.scanRules.contains($0.rule)
                  }),
                  planned.guardTargets.allSatisfy({ $0.actionID == action.id }) else {
                throw SereinError.planMismatch
            }
        }
        guard Date().timeIntervalSince(plan.createdAt) <= Self.planLifetime else {
            throw SereinError.stalePlan
        }
        if let reason = plan.blockingReasons.first { throw SereinError.planBlocked(reason) }
        if actions.contains(where: { $0.risk == .critical }), actions.count != 1 {
            throw SereinError.criticalActionMustBeStandalone
        }
    }

    func validate(
        actions: [MaintenanceAction],
        authorization: SafetyAuthorization?,
        criticalActionsEnabled: Bool
    ) throws {
        guard let maximumRisk = actions.map(\.risk).max(by: riskOrder) else { return }
        guard maximumRisk != .standard else { return }
        guard let authorization, authorization.acknowledged else {
            throw SereinError.missingAuthorization
        }
        guard Date().timeIntervalSince(authorization.issuedAt) <= Self.authorizationLifetime else {
            throw SereinError.missingAuthorization
        }
        guard riskRank(authorization.maximumRisk) >= riskRank(maximumRisk) else {
            throw SereinError.missingAuthorization
        }
        if maximumRisk == .critical {
            guard criticalActionsEnabled else { throw SereinError.criticalActionsDisabled }
            guard actions.count == 1,
                  authorization.confirmationPhrase == Self.criticalPhrase(for: actions.first) else {
                throw SereinError.invalidConfirmationPhrase
            }
        }
    }

    func validateResolvedPath(_ url: URL, homeURL: URL, temporaryURL: URL, recoveryURL: URL) throws {
        let path = canonicalPath(url)
        let home = canonicalPath(homeURL)
        let temporary = canonicalPath(temporaryURL)
        let recovery = canonicalPath(recoveryURL)

        let isInsideHome = path.hasPrefix(home + "/")
        let isInsideTemporary = path.hasPrefix(temporary + "/") || path == temporary
        let forbiddenRoots: Set<String> = ["/", home, home + "/Library", temporary, recovery]

        guard (isInsideHome || isInsideTemporary), !forbiddenRoots.contains(path) else {
            throw SereinError.unsafePath(path)
        }
        guard !path.hasPrefix(recovery + "/") else {
            throw SereinError.unsafePath(path)
        }
    }

    func validateCandidate(_ candidate: URL, under ruleRoot: URL, scope: PathScope) throws {
        let candidatePath = canonicalPath(candidate)
        let rootPath = canonicalPath(ruleRoot)
        switch scope {
        case .item:
            guard candidatePath == rootPath else { throw SereinError.unsafePath(candidatePath) }
        case .contents:
            guard candidatePath.hasPrefix(rootPath + "/") else {
                throw SereinError.unsafePath(candidatePath)
            }
        }
    }

    private func canonicalPath(_ url: URL) -> String {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        // FileManager may return /private/var while a URL constructed from NSTemporaryDirectory
        // retains /var. They are the same macOS filesystem location, so normalize both spellings.
        if path == "/private/var" { return "/var" }
        if path.hasPrefix("/private/var/") { return String(path.dropFirst("/private".count)) }
        if path == "/private/tmp" { return "/tmp" }
        if path.hasPrefix("/private/tmp/") { return String(path.dropFirst("/private".count)) }
        return path
    }

    private func riskOrder(_ lhs: RiskLevel, _ rhs: RiskLevel) -> Bool {
        riskRank(lhs) < riskRank(rhs)
    }

    private func riskRank(_ risk: RiskLevel) -> Int {
        switch risk {
        case .standard: 0
        case .sensitive: 1
        case .critical: 2
        }
    }
}
