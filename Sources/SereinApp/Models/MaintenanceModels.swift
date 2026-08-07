import Foundation

enum RiskLevel: String, CaseIterable, Codable, Hashable, Identifiable {
    case standard
    case sensitive
    case critical

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: "Standard"
        case .sensitive: "Use with care"
        case .critical: "Extreme caution"
        }
    }

    var shortTitle: String {
        switch self {
        case .standard: "Standard"
        case .sensitive: "Care"
        case .critical: "Critical"
        }
    }

    var explanation: String {
        switch self {
        case .standard:
            "Previewed first and moved into Serein Recovery whenever anything changes."
        case .sensitive:
            "May sign you out, remove developer artifacts, or rebuild an operating-system index."
        case .critical:
            "Irreversible by design. Requires an explicit phrase and a ten-second safety delay."
        }
    }

    var confirmationDelay: Int {
        switch self {
        case .standard: 0
        case .sensitive: 3
        case .critical: 10
        }
    }
}

enum MaintenanceCategory: String, CaseIterable, Codable, Hashable, Identifiable {
    case insights
    case system
    case interface
    case network
    case browsers
    case communication
    case development
    case creative
    case privacy
    case advanced

    var id: String { rawValue }

    var title: String {
        switch self {
        case .insights: "Insights"
        case .system: "System care"
        case .interface: "Interface"
        case .network: "Network"
        case .browsers: "Browsers"
        case .communication: "Communication"
        case .development: "Development"
        case .creative: "Creative & AI"
        case .privacy: "Privacy"
        case .advanced: "Advanced"
        }
    }

    var icon: String {
        switch self {
        case .insights: "sparkle.magnifyingglass"
        case .system: "macbook.and.iphone"
        case .interface: "slider.horizontal.3"
        case .network: "network"
        case .browsers: "safari"
        case .communication: "bubble.left.and.bubble.right.fill"
        case .development: "hammer.fill"
        case .creative: "wand.and.stars"
        case .privacy: "hand.raised.fill"
        case .advanced: "exclamationmark.shield.fill"
        }
    }
}

enum PathScope: String, Codable, Hashable {
    case item
    case contents
}

struct PathRule: Codable, Hashable {
    let location: String
    let scope: PathScope
    let label: String
    let minimumAgeDays: Int?

    init(
        _ location: String,
        scope: PathScope = .contents,
        label: String,
        minimumAgeDays: Int? = nil
    ) {
        self.location = location
        self.scope = scope
        self.label = label
        self.minimumAgeDays = minimumAgeDays
    }
}

enum DiagnosticKind: String, Codable, Hashable {
    case diskCapacity
    case memoryPressure
    case processorLoad
    case batteryHealth
    case startupItems
    case loginItems
    case largeFiles
    case oldDownloads
}

struct CommandSpec: Codable, Hashable {
    let executableCandidates: [String]
    let arguments: [String]
    let preview: String
    /// Runs through the macOS authentication dialog instead of the current user.
    /// See `ActionExecutor.runPrivileged` for how the argument vector is quoted.
    let privileged: Bool

    init(
        _ executableCandidates: [String],
        arguments: [String],
        preview: String,
        privileged: Bool = false
    ) {
        self.executableCandidates = executableCandidates
        self.arguments = arguments
        self.preview = preview
        self.privileged = privileged
    }

    // Décodage tolérant : un plan sérialisé avant l'introduction des opérations
    // privilégiées ne contient pas la clé, et vaut alors « non privilégié ».
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        executableCandidates = try container.decode([String].self, forKey: .executableCandidates)
        arguments = try container.decode([String].self, forKey: .arguments)
        preview = try container.decode(String.self, forKey: .preview)
        privileged = try container.decodeIfPresent(Bool.self, forKey: .privileged) ?? false
    }
}

// MARK: - Preferences

enum PreferenceValue: Codable, Hashable {
    case boolean(Bool)
    case string(String)
    case integer(Int)
    case number(Double)

    /// Arguments passed to `defaults write <domain> <key> …`.
    var defaultsArguments: [String] {
        switch self {
        case .boolean(let value): ["-bool", value ? "true" : "false"]
        case .string(let value): ["-string", value]
        case .integer(let value): ["-int", String(value)]
        case .number(let value): ["-float", String(value)]
        }
    }

    /// Valeur telle que `defaults read` la restitue, pour reconnaître l'état courant.
    var readRepresentation: String {
        switch self {
        case .boolean(let value): value ? "1" : "0"
        case .string(let value): value
        case .integer(let value): String(value)
        case .number(let value): String(value)
        }
    }
}

struct PreferenceOption: Codable, Hashable, Identifiable {
    let id: String
    let label: String
    let value: PreferenceValue

    init(_ id: String, _ label: String, _ value: PreferenceValue) {
        self.id = id
        self.label = label
        self.value = value
    }
}

enum PreferenceStyle: String, Codable, Hashable {
    /// Deux états, présentés comme un interrupteur.
    case toggle
    /// Plus de deux valeurs, présentées comme une liste déroulante.
    case choice
}

/// Un réglage macOS piloté par `defaults`, avec lecture de l'état courant.
///
/// Contrairement à un nettoyage, un réglage n'a pas de cible fichier : le plan
/// enregistre la valeur choisie (`PlannedAction.preferenceSelection`) et
/// l'exécuteur n'applique que celle-là.
struct PreferenceSpec: Codable, Hashable {
    let domain: String
    let key: String
    let style: PreferenceStyle
    let options: [PreferenceOption]
    /// Identifiant d'option supposé quand la clé est absente des préférences,
    /// c'est-à-dire le comportement de macOS par défaut.
    let fallbackOptionID: String
    /// Processus à relancer pour que le réglage prenne effet.
    let relaunch: [String]

    init(
        domain: String,
        key: String,
        style: PreferenceStyle = .toggle,
        options: [PreferenceOption],
        fallbackOptionID: String,
        relaunch: [String] = []
    ) {
        self.domain = domain
        self.key = key
        self.style = style
        self.options = options
        self.fallbackOptionID = fallbackOptionID
        self.relaunch = relaunch
    }

    func option(id: String) -> PreferenceOption? {
        options.first { $0.id == id }
    }

    var readPreview: String {
        "/usr/bin/defaults read \(domain) \(key)"
    }

    func writePreview(for option: PreferenceOption) -> String {
        let value = option.value.defaultsArguments.joined(separator: " ")
        var preview = "/usr/bin/defaults write \(domain) \(key) \(value)"
        for process in relaunch { preview += " && /usr/bin/killall \(process)" }
        return preview
    }

    /// Reconnaît l'identifiant d'option correspondant à une sortie de `defaults read`.
    func optionID(matching rawValue: String) -> String? {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return options.first { $0.value.readRepresentation.caseInsensitiveCompare(trimmed) == .orderedSame }?.id
    }
}

enum SpecialOperation: String, Codable, Hashable {
    case purgeRecoveryVault
}

enum ActionOperation: Codable, Hashable {
    case inspect(DiagnosticKind)
    case recoverableCleanup
    case command(CommandSpec)
    /// Plusieurs commandes exécutées dans l'ordre. Chacune est validée et gelée
    /// séparément, exactement comme une commande unique.
    case commands([CommandSpec])
    case preference(PreferenceSpec)
    case special(SpecialOperation)

    /// Toutes les commandes portées par l'opération, quel que soit son type.
    var commandSpecs: [CommandSpec] {
        switch self {
        case .command(let spec): [spec]
        case .commands(let specs): specs
        case .inspect, .recoverableCleanup, .preference, .special: []
        }
    }

    var requiresAdministrator: Bool {
        commandSpecs.contains { $0.privileged }
    }
}

struct MaintenanceAction: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let details: String
    let category: MaintenanceCategory
    let risk: RiskLevel
    let icon: String
    let tags: [String]
    let scanRules: [PathRule]
    let operation: ActionOperation
    let defaultSelected: Bool
    let reversible: Bool
    let requiresFullDiskAccess: Bool
    let caution: String?

    init(
        id: String,
        title: String,
        subtitle: String,
        details: String,
        category: MaintenanceCategory,
        risk: RiskLevel = .standard,
        icon: String,
        tags: [String] = [],
        scanRules: [PathRule] = [],
        operation: ActionOperation,
        defaultSelected: Bool = false,
        reversible: Bool = true,
        requiresFullDiskAccess: Bool = false,
        caution: String? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.details = details
        self.category = category
        self.risk = risk
        self.icon = icon
        self.tags = tags
        self.scanRules = scanRules
        self.operation = operation
        self.defaultSelected = defaultSelected
        self.reversible = reversible
        self.requiresFullDiskAccess = requiresFullDiskAccess
        self.caution = caution
    }
}

enum ScanStatus: String, Codable, Hashable {
    case ready
    case empty
    case informational
    case unavailable
    case permissionDenied
    case failed
}

struct ActionScanResult: Identifiable, Codable, Hashable {
    var id: String { actionID }
    let actionID: String
    let status: ScanStatus
    let fileCount: Int
    let candidateBytes: Int64
    let observedBytes: Int64
    let summary: String
    let samplePaths: [String]
    let scannedAt: Date
}

struct ResourceFingerprint: Codable, Hashable {
    let fileIdentifier: String
    let volumeIdentifier: String
    let modificationDate: Date
    let newestTreeModificationDate: Date
    let entryCount: Int
    let bytes: Int64
    let metadataDigest: String
}

struct PlannedFileTarget: Identifiable, Codable, Hashable {
    let id: UUID
    let actionID: String
    let rule: PathRule
    let path: String
    let displayPath: String
    let fingerprint: ResourceFingerprint

    var bytes: Int64 { fingerprint.bytes }
}

struct PlanObservation: Identifiable, Codable, Hashable {
    let id: UUID
    let path: String
    let displayPath: String
    let bytes: Int64
}

struct PlannedAction: Identifiable, Codable, Hashable {
    var id: String { actionID }
    let actionID: String
    let operation: ActionOperation
    let fileTargets: [PlannedFileTarget]
    let guardTargets: [PlannedFileTarget]
    let observations: [PlanObservation]
    let notes: [String]
    let blockingReason: String?
    /// Pour une opération `.preference` : l'identifiant d'option figé au moment
    /// de la revue. L'exécuteur n'appliquera que celle-ci.
    let preferenceSelection: String?

    init(
        actionID: String,
        operation: ActionOperation,
        fileTargets: [PlannedFileTarget],
        guardTargets: [PlannedFileTarget],
        observations: [PlanObservation],
        notes: [String],
        blockingReason: String?,
        preferenceSelection: String? = nil
    ) {
        self.actionID = actionID
        self.operation = operation
        self.fileTargets = fileTargets
        self.guardTargets = guardTargets
        self.observations = observations
        self.notes = notes
        self.blockingReason = blockingReason
        self.preferenceSelection = preferenceSelection
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        actionID = try container.decode(String.self, forKey: .actionID)
        operation = try container.decode(ActionOperation.self, forKey: .operation)
        fileTargets = try container.decode([PlannedFileTarget].self, forKey: .fileTargets)
        guardTargets = try container.decode([PlannedFileTarget].self, forKey: .guardTargets)
        observations = try container.decode([PlanObservation].self, forKey: .observations)
        notes = try container.decode([String].self, forKey: .notes)
        blockingReason = try container.decodeIfPresent(String.self, forKey: .blockingReason)
        preferenceSelection = try container.decodeIfPresent(String.self, forKey: .preferenceSelection)
    }
}

struct ExecutionPlan: Identifiable, Codable, Hashable {
    let id: UUID
    let createdAt: Date
    let actions: [PlannedAction]

    var actionIDs: [String] { actions.map(\.actionID) }
    var fileTargetCount: Int { actions.reduce(0) { $0 + $1.fileTargets.count } }
    var candidateBytes: Int64 {
        actions.flatMap(\.fileTargets).reduce(0) { $0 + $1.bytes }
    }
    var blockingReasons: [String] { actions.compactMap(\.blockingReason) }
}

struct RecoveryItem: Codable, Hashable, Identifiable {
    let id: UUID
    let actionID: String
    let originalPath: String
    let recoveryPath: String
    let bytes: Int64
}

enum RecoveryManifestState: String, Codable, Hashable {
    case preparing
    case committed
}

struct RecoveryManifest: Codable, Hashable, Identifiable {
    let id: UUID
    let planID: UUID
    let createdAt: Date
    var updatedAt: Date
    var state: RecoveryManifestState
    var items: [RecoveryItem]
}

struct ExecutionOutcome: Codable, Hashable, Identifiable {
    let id: UUID
    let planID: UUID
    let startedAt: Date
    let completedAt: Date
    let actionIDs: [String]
    let dryRun: Bool
    let plannedItems: Int
    let plannedBytes: Int64
    let movedItems: Int
    let stagedBytes: Int64
    let permanentlyRemovedBytes: Int64
    let commandCount: Int
    let failedOperations: Int
    let skippedItems: Int
    let notes: [String]
    let manifestPath: String?
}

struct SafetyAuthorization: Hashable {
    let maximumRisk: RiskLevel
    let confirmationPhrase: String
    let acknowledged: Bool
    let issuedAt: Date
}

enum SereinError: LocalizedError {
    case unsafePath(String)
    case missingAuthorization
    case invalidConfirmationPhrase
    case criticalActionsDisabled
    case unavailableCommand(String)
    case commandFailed(String)
    case restoreConflict(String)
    case planMismatch
    case stalePlan
    case planBlocked(String)
    case criticalActionMustBeStandalone
    case preferenceSelectionMissing(String)
    case unknownPreferenceOption(String)
    case administratorAuthorizationDeclined

    var errorDescription: String? {
        switch self {
        case .unsafePath(let path): "Serein refused an unsafe path: \(path)"
        case .missingAuthorization: "This operation requires a fresh safety authorization."
        case .invalidConfirmationPhrase: "The confirmation phrase does not match."
        case .criticalActionsDisabled: "Critical actions are disabled in Settings."
        case .unavailableCommand(let command): "Required command is unavailable: \(command)"
        case .commandFailed(let message): "The command failed: \(message)"
        case .restoreConflict(let path): "Restore stopped because an item already exists at \(path)."
        case .planMismatch: "The execution plan no longer matches the selected actions. Build a new plan."
        case .stalePlan: "The execution plan expired. Review a fresh plan before continuing."
        case .planBlocked(let reason): "The plan is blocked: \(reason)"
        case .criticalActionMustBeStandalone: "Critical actions must be reviewed and executed one at a time."
        case .preferenceSelectionMissing(let id): "No setting value was frozen in the plan for \(id)."
        case .unknownPreferenceOption(let id): "The plan referenced an unknown setting value: \(id)."
        case .administratorAuthorizationDeclined: "Administrator authorisation was declined."
        }
    }
}
