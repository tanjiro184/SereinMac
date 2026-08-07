import AppKit
import Foundation
import SwiftUI

enum NavigationPage: String, CaseIterable, Identifiable {
    case dashboard
    case smartCare
    case library
    case history
    case safety
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: "Overview"
        case .smartCare: "Smart Care"
        case .library: "Action Library"
        case .history: "Recovery & History"
        case .safety: "Safety Center"
        case .settings: "Settings"
        }
    }

    var icon: String {
        switch self {
        case .dashboard: "square.grid.2x2.fill"
        case .smartCare: "sparkles.rectangle.stack.fill"
        case .library: "square.stack.3d.up.fill"
        case .history: "clock.arrow.trianglehead.counterclockwise.rotate.90"
        case .safety: "checkmark.shield.fill"
        case .settings: "gearshape.fill"
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var selectedPage: NavigationPage = .dashboard
    @Published var selectedActionIDs: Set<String>
    @Published var scanResults: [String: ActionScanResult] = [:]
    @Published var history: [ExecutionOutcome] = []
    @Published var isScanning = false
    @Published var isPlanning = false
    @Published var isExecuting = false
    @Published var scanProgress = 0.0
    @Published var currentActivity = "Ready when you are"
    @Published var lastError: String?
    @Published var lastSuccess: String?
    @Published var searchText = ""
    @Published var categoryFilter: MaintenanceCategory?
    @Published var riskFilter: RiskLevel?
    @Published var dryRun = true
    @Published var criticalActionsEnabled = false
    @Published var protectedAccessDetected = FullDiskAccessManager().protectedLocationAccessDetected
    @Published var showExecutionConfirmation = false
    @Published private(set) var pendingExecutionIDs: Set<String> = []
    @Published private(set) var pendingPlan: ExecutionPlan?
    /// Valeur choisie pour chaque module `.preference`, par identifiant d'action.
    /// Initialisée avec l'état réellement en vigueur sur la machine.
    @Published var preferenceSelections: [String: String] = [:]
    @Published private(set) var isReadingPreferences = false

    let actions = ActionCatalog.all
    private let scanEngine: ScanEngine
    private let executor: ActionExecutor
    private let historyStore: HistoryStore
    private let accessManager = FullDiskAccessManager()
    private let ownerAuthenticator = DeviceOwnerAuthenticator()

    init(
        scanEngine: ScanEngine = ScanEngine(),
        executor: ActionExecutor = ActionExecutor(),
        historyStore: HistoryStore = HistoryStore()
    ) {
        self.scanEngine = scanEngine
        self.executor = executor
        self.historyStore = historyStore
        self.selectedActionIDs = Set(ActionCatalog.all.filter(\.defaultSelected).map(\.id))

        let arguments = CommandLine.arguments
        if let pageFlag = arguments.firstIndex(of: "--page"),
           arguments.indices.contains(pageFlag + 1),
           let requestedPage = NavigationPage(rawValue: arguments[pageFlag + 1]) {
            self.selectedPage = requestedPage
        }

        Task { [weak self] in
            guard let self else { return }
            self.history = await historyStore.load()
            if arguments.contains("--show-plan") {
                try? await Task.sleep(for: .milliseconds(350))
                self.requestExecution(for: self.selectedActions)
            }
        }
    }

    var selectedActions: [MaintenanceAction] {
        actions.filter { selectedActionIDs.contains($0.id) }
    }

    var pendingActions: [MaintenanceAction] {
        actions.filter { pendingExecutionIDs.contains($0.id) }
    }

    var filteredActions: [MaintenanceAction] {
        actions.filter { action in
            let matchesCategory = categoryFilter.map { action.category == $0 } ?? true
            let matchesRisk = riskFilter.map { action.risk == $0 } ?? true
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty || [action.title, action.subtitle, action.details]
                .joined(separator: " ")
                .localizedCaseInsensitiveContains(query)
            return matchesCategory && matchesRisk && matchesSearch
        }
    }

    var selectedBytes: Int64 {
        estimatedBytes(for: selectedActionIDs)
    }

    var maximumSelectedRisk: RiskLevel {
        maximumRisk(in: selectedActions)
    }

    var pendingBytes: Int64 {
        pendingPlan?.candidateBytes ?? 0
    }

    var maximumPendingRisk: RiskLevel {
        maximumRisk(in: pendingActions)
    }

    var selectedStandardActions: [MaintenanceAction] {
        selectedActions.filter { $0.risk == .standard }
    }

    var selectedStandardBytes: Int64 {
        estimatedBytes(for: Set(selectedStandardActions.map(\.id)))
    }

    private func maximumRisk(in candidates: [MaintenanceAction]) -> RiskLevel {
        if candidates.contains(where: { $0.risk == .critical }) { return .critical }
        if candidates.contains(where: { $0.risk == .sensitive }) { return .sensitive }
        return .standard
    }

    private func estimatedBytes(for actionIDs: Set<String>) -> Int64 {
        actionIDs.reduce(0) { $0 + (scanResults[$1]?.candidateBytes ?? 0) }
    }

    var readyResultCount: Int {
        scanResults.values.filter { $0.status == .ready }.count
    }

    func toggle(_ action: MaintenanceAction) {
        if selectedActionIDs.contains(action.id) {
            selectedActionIDs.remove(action.id)
        } else {
            if action.risk == .critical {
                selectedActionIDs = [action.id]
                return
            }
            selectedActionIDs.subtract(actions.filter { $0.risk == .critical }.map(\.id))
            selectedActionIDs.insert(action.id)
        }
    }

    func selectAllStandard() {
        selectedActionIDs = Set(actions.filter { $0.risk == .standard }.map(\.id))
    }

    func clearSelection() {
        selectedActionIDs.removeAll()
    }

    func requestExecution(for targets: [MaintenanceAction]) {
        guard !targets.isEmpty, !isExecuting, !isPlanning else { return }
        if targets.contains(where: { $0.risk == .critical }), targets.count != 1 {
            lastError = SereinError.criticalActionMustBeStandalone.localizedDescription
            return
        }
        pendingExecutionIDs = Set(targets.map(\.id))
        pendingPlan = nil
        isPlanning = true
        currentActivity = "Freezing an exact execution plan"
        let targetIDs = pendingExecutionIDs
        let selections = preferenceSelections
        Task { [weak self] in
            guard let self else { return }
            let plan = await self.scanEngine.makeExecutionPlan(
                for: targets,
                preferenceSelections: selections
            )
            guard self.pendingExecutionIDs == targetIDs else {
                self.isPlanning = false
                return
            }
            self.pendingPlan = plan
            self.isPlanning = false
            self.currentActivity = "Plan ready for review"
            self.showExecutionConfirmation = true
        }
    }

    func clearPendingExecution() {
        pendingExecutionIDs.removeAll()
        pendingPlan = nil
    }

    // MARK: - Réglages système

    var preferenceActions: [(id: String, spec: PreferenceSpec)] {
        actions.compactMap { action in
            guard case .preference(let spec) = action.operation else { return nil }
            return (action.id, spec)
        }
    }

    /// Lit sur la machine la valeur en vigueur de chaque réglage, pour que les
    /// interrupteurs reflètent la réalité et non une valeur supposée.
    func refreshPreferenceStates() {
        let specs = preferenceActions
        guard !specs.isEmpty, !isReadingPreferences else { return }
        isReadingPreferences = true
        Task { [weak self] in
            guard let self else { return }
            var resolved: [String: String] = [:]
            for entry in specs {
                resolved[entry.id] = await self.scanEngine.currentPreferenceOptionID(for: entry.spec)
            }
            self.preferenceSelections.merge(resolved) { _, fresh in fresh }
            self.isReadingPreferences = false
        }
    }

    /// Choisit la valeur d'un réglage. Le module est sélectionné du même geste
    /// s'il ne l'était pas : choisir une valeur sans rien appliquer n'aurait
    /// aucun sens.
    func selectPreference(_ action: MaintenanceAction, optionID: String) {
        guard case .preference(let spec) = action.operation, spec.option(id: optionID) != nil else { return }
        preferenceSelections[action.id] = optionID
        if !selectedActionIDs.contains(action.id) { toggle(action) }
    }

    func preferenceSelection(for action: MaintenanceAction) -> String? {
        guard case .preference(let spec) = action.operation else { return nil }
        return preferenceSelections[action.id] ?? spec.fallbackOptionID
    }

    func smartScan() {
        let standardActions = actions.filter { $0.risk == .standard }
        scan(standardActions, label: "Scanning \(standardActions.count) standard modules")
    }

    func scanSelection() {
        scan(selectedActions, label: "Scanning selected modules")
    }

    func scan(_ targets: [MaintenanceAction], label: String) {
        guard !isScanning, !targets.isEmpty else { return }
        isScanning = true
        scanProgress = 0
        lastError = nil
        currentActivity = label
        protectedAccessDetected = accessManager.protectedLocationAccessDetected

        Task { [weak self] in
            guard let self else { return }
            for (index, action) in targets.enumerated() {
                guard !Task.isCancelled else { break }
                self.currentActivity = "Inspecting \(action.title)"
                let result = await self.scanEngine.scan(action)
                self.scanResults[action.id] = result
                self.scanProgress = Double(index + 1) / Double(targets.count)
            }
            self.currentActivity = "Scan complete"
            self.isScanning = false
            self.lastSuccess = "Reviewed \(targets.count) modules locally."
        }
    }

    func executePendingSelection(authorization: SafetyAuthorization?) {
        guard let plan = pendingPlan else { return }
        let targets = pendingActions
        guard !isExecuting, !targets.isEmpty else { return }
        isExecuting = true
        lastError = nil
        lastSuccess = nil
        currentActivity = dryRun ? "Simulating safely" : "Staging selected items"
        let simulation = dryRun
        let criticalEnabled = criticalActionsEnabled
        let requiresOwnerAuthentication = !simulation && targets.contains { $0.risk == .critical }
        pendingExecutionIDs.removeAll()
        pendingPlan = nil

        Task { [weak self] in
            guard let self else { return }
            do {
                if requiresOwnerAuthentication {
                    let authenticated = try await self.ownerAuthenticator.authenticate(
                        reason: "Confirm this standalone irreversible Serein action."
                    )
                    guard authenticated else { throw SereinError.missingAuthorization }
                }
                let outcome = try await self.executor.execute(
                    plan: plan,
                    actions: targets,
                    dryRun: simulation,
                    authorization: authorization,
                    criticalActionsEnabled: criticalEnabled
                )
                self.history = try await self.historyStore.append(outcome)
                if outcome.failedOperations > 0 {
                    self.lastError = "The run finished with \(outcome.failedOperations) blocked or failed operation\(outcome.failedOperations == 1 ? "" : "s"). Review History for details."
                } else if simulation {
                    self.lastSuccess = "Plan simulated: \(outcome.plannedItems) exact target\(outcome.plannedItems == 1 ? "" : "s") reviewed; no target changed."
                } else if outcome.permanentlyRemovedBytes > 0 {
                    self.lastSuccess = "Critical purge complete: \(ByteCountFormatter.serein.string(fromByteCount: outcome.permanentlyRemovedBytes)) removed permanently."
                } else if outcome.movedItems > 0 {
                    self.lastSuccess = "Run complete: \(outcome.movedItems) item\(outcome.movedItems == 1 ? "" : "s") staged. Space remains occupied until Recovery is purged."
                } else if outcome.commandCount > 0 {
                    self.lastSuccess = "Completed \(outcome.commandCount) reviewed command\(outcome.commandCount == 1 ? "" : "s")."
                } else {
                    self.lastSuccess = "Plan completed; no target required a change."
                }
                if !simulation { self.scanResults.removeAll() }
            } catch {
                self.lastError = error.localizedDescription
            }
            self.isExecuting = false
            self.currentActivity = "Ready when you are"
        }
    }

    func restore(_ outcome: ExecutionOutcome) {
        guard let manifestPath = outcome.manifestPath, !isExecuting else { return }
        isExecuting = true
        currentActivity = "Restoring staged items"
        Task { [weak self] in
            guard let self else { return }
            do {
                let count = try await self.executor.restore(manifestPath: manifestPath)
                self.lastSuccess = "Restored \(count) item\(count == 1 ? "" : "s") to the original locations."
            } catch {
                self.lastError = error.localizedDescription
            }
            self.isExecuting = false
            self.currentActivity = "Ready when you are"
        }
    }

    func refreshPermissions() {
        protectedAccessDetected = accessManager.protectedLocationAccessDetected
    }

    func openFullDiskAccessSettings() {
        accessManager.openSystemSettings()
    }

    func revealRecovery() {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Serein/Recovery", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
