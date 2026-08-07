import SwiftUI

struct ExecutionConfirmationView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var acknowledged = false
    @State private var confirmationPhrase = ""
    @State private var secondsRemaining = 0

    private var risk: RiskLevel { state.maximumPendingRisk }
    private var isSimulation: Bool { state.dryRun }
    private var plan: ExecutionPlan? { state.pendingPlan }
    private var criticalPhrase: String { SafetyPolicy.criticalPhrase(for: state.pendingActions.first) }
    private var recoveryModuleCount: Int {
        state.pendingActions.filter {
            if case .recoverableCleanup = $0.operation { return true }
            return false
        }.count
    }

    private var canProceed: Bool {
        guard plan?.blockingReasons.isEmpty == true else { return false }
        if isSimulation { return true }
        guard secondsRemaining == 0 else { return false }
        switch risk {
        case .standard: return true
        case .sensitive: return acknowledged
        case .critical:
            return acknowledged
                && state.criticalActionsEnabled
                && confirmationPhrase == criticalPhrase
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    Image(systemName: isSimulation ? "eye.fill" : risk.icon)
                        .font(.system(size: 30))
                        .foregroundStyle(isSimulation ? SereinTheme.ice : risk.color)
                        .frame(width: 58, height: 58)
                        .background((isSimulation ? SereinTheme.ice : risk.color).opacity(0.12), in: RoundedRectangle(cornerRadius: 17))
                    VStack(alignment: .leading, spacing: 5) {
                        Text(isSimulation ? "Simulate this plan?" : confirmationTitle)
                            .font(.title2.bold())
                        Text(isSimulation
                             ? "Serein will calculate every target and outcome without moving files or running commands."
                             : (risk == .standard && !stagesFiles
                                ? "Nothing is deleted or moved. Serein runs exactly the commands listed below, and nothing else."
                                : risk.explanation))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    RiskBadge(risk: risk)
                }

                HStack(spacing: 14) {
                    summary("\(plan?.fileTargetCount ?? 0)", "exact targets", "scope")
                    summary(ByteCountFormatter.serein.string(fromByteCount: state.pendingBytes), "to stage", "archivebox.fill")
                    summary(recoveryModuleCount.description, "Recovery modules", "arrow.uturn.backward.circle.fill")
                }

                ScrollView {
                    LazyVStack(spacing: 8) {
                        if let plan {
                            ForEach(plan.actions) { plannedAction in
                                if let action = state.actions.first(where: { $0.id == plannedAction.actionID }) {
                                    PlanReviewRow(action: action, plannedAction: plannedAction)
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: 320)

                if (plan?.candidateBytes ?? 0) > 0 {
                    Label(
                        "Staging removes data from its original app location but does not free disk space. Space is reclaimed only after the separate, irreversible Recovery purge.",
                        systemImage: "externaldrive.badge.exclamationmark"
                    )
                    .font(.caption.weight(.medium))
                    .foregroundStyle(SereinTheme.warning)
                }

                if let reason = plan?.blockingReasons.first {
                    Label(reason, systemImage: "xmark.octagon.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(SereinTheme.critical)
                }

                if !isSimulation, risk != .standard {
                    Toggle(isOn: $acknowledged) {
                        Text(risk == .critical
                             ? "I understand that the selected critical operation is irreversible."
                             : "I reviewed the selected sensitive actions and understand their effects.")
                            .font(.callout.weight(.medium))
                    }
                    .toggleStyle(.checkbox)
                }

                if !isSimulation, risk == .critical {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Type \(criticalPhrase) to continue")
                            .font(.caption.weight(.semibold)).foregroundStyle(risk.color)
                        TextField(criticalPhrase, text: $confirmationPhrase)
                            .textFieldStyle(.roundedBorder)
                        if !state.criticalActionsEnabled {
                            Label("Critical actions are still disabled in Settings.", systemImage: "lock.fill")
                                .font(.caption.weight(.semibold)).foregroundStyle(SereinTheme.critical)
                        }
                    }
                }

                if !isSimulation, secondsRemaining > 0 {
                    HStack(spacing: 9) {
                        ProgressView().controlSize(.small)
                        Text("Safety delay: \(secondsRemaining) second\(secondsRemaining == 1 ? "" : "s")")
                            .font(.callout.weight(.semibold).monospacedDigit())
                    }
                    .foregroundStyle(risk.color)
                }
            }
            .padding(24)

            Divider()

            HStack {
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button {
                    let authorization: SafetyAuthorization? = isSimulation || risk == .standard
                        ? nil
                        : SafetyAuthorization(
                            maximumRisk: risk,
                            confirmationPhrase: confirmationPhrase,
                            acknowledged: acknowledged,
                            issuedAt: Date()
                        )
                    state.executePendingSelection(authorization: authorization)
                    dismiss()
                } label: {
                    Label(proceedTitle, systemImage: isSimulation ? "eye.fill" : (risk == .critical ? "exclamationmark.octagon.fill" : "archivebox.fill"))
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!canProceed)
                .keyboardShortcut(.defaultAction)
            }
            .padding(18)
            .background(.regularMaterial)
        }
        .frame(width: 780, height: 760)
        .task {
            secondsRemaining = isSimulation ? 0 : risk.confirmationDelay
            while secondsRemaining > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                secondsRemaining -= 1
            }
        }
    }

    /// Vrai quand le plan ne déplace aucun fichier — réglages système, commandes
    /// et diagnostics. Le vocabulaire du coffre Recovery n'a alors aucun sens.
    private var stagesFiles: Bool {
        (plan?.fileTargetCount ?? 0) > 0
    }

    private var confirmationTitle: String {
        switch risk {
        case .standard: stagesFiles ? "Stage selected items?" : "Apply the reviewed plan?"
        case .sensitive: "Proceed with care?"
        case .critical: "Confirm an irreversible operation"
        }
    }

    private var proceedTitle: String {
        if isSimulation { return "Run simulation" }
        return switch risk {
        case .standard: stagesFiles ? "Stage in Recovery" : "Apply plan"
        case .sensitive: "Execute reviewed plan"
        case .critical: "Execute critical action"
        }
    }

    private func summary(_ value: String, _ label: String, _ icon: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon).foregroundStyle(SereinTheme.teal)
            VStack(alignment: .leading, spacing: 1) {
                Text(value).font(.headline.monospacedDigit())
                Text(label).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct PlanReviewRow: View {
    let action: MaintenanceAction
    let plannedAction: PlannedAction
    @State private var expanded: Bool

    init(action: MaintenanceAction, plannedAction: PlannedAction) {
        self.action = action
        self.plannedAction = plannedAction
        _expanded = State(initialValue: action.risk != .standard || plannedAction.fileTargets.count <= 3)
    }

    private var visibleItems: [PlanObservation] {
        if !plannedAction.fileTargets.isEmpty {
            return plannedAction.fileTargets.map {
                PlanObservation(id: $0.id, path: $0.path, displayPath: $0.displayPath, bytes: $0.bytes)
            }
        }
        return plannedAction.observations
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                CategoryIcon(category: action.category, icon: action.icon, size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(action.title).font(.callout.weight(.semibold))
                    Text(action.subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                RiskBadge(risk: action.risk)
            }

            operationDetails

            if !visibleItems.isEmpty {
                DisclosureGroup(isExpanded: $expanded) {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(visibleItems) { item in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Image(systemName: "doc.text.magnifyingglass")
                                    .foregroundStyle(action.risk.color)
                                Text(item.displayPath)
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                    .lineLimit(2)
                                Spacer(minLength: 12)
                                Text(ByteCountFormatter.serein.string(fromByteCount: item.bytes))
                                    .font(.caption2.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.top, 7)
                } label: {
                    Text("Review all \(visibleItems.count) inventoried path\(visibleItems.count == 1 ? "" : "s")")
                        .font(.caption.weight(.semibold))
                }
            }

            if let reason = plannedAction.blockingReason {
                Label(reason, systemImage: "xmark.octagon.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(SereinTheme.critical)
            }

            ForEach(Array(plannedAction.notes.prefix(3).enumerated()), id: \.offset) { _, note in
                Label(note, systemImage: "info.circle")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(11)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private var operationDetails: some View {
        switch plannedAction.operation {
        case .inspect:
            Label("Read-only — no filesystem target and no maintenance command", systemImage: "eye.fill")
                .foregroundStyle(SereinTheme.ice)

        case .recoverableCleanup:
            Label(
                "\(plannedAction.fileTargets.count) frozen target\(plannedAction.fileTargets.count == 1 ? "" : "s") · metadata fingerprint checked again before every move",
                systemImage: "fingerprint"
            )
            .foregroundStyle(SereinTheme.success)

        case .command(let command):
            commandDetails([command])

        case .commands(let commands):
            commandDetails(commands)

        case .preference(let spec):
            VStack(alignment: .leading, spacing: 5) {
                Label("System setting — written with defaults, no shell", systemImage: "slider.horizontal.3")
                    .foregroundStyle(action.risk.color)
                if let selection = plannedAction.preferenceSelection,
                   let option = spec.option(id: selection) {
                    Text("\(spec.domain) \(spec.key) → \(option.label)")
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                    ForEach(
                        Array(PreferenceCommandFactory.applyCommands(for: spec, option: option).enumerated()),
                        id: \.offset
                    ) { _, command in
                        Text(command.preview)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                } else {
                    Text("No value selected — nothing will be written.")
                        .font(.caption)
                        .foregroundStyle(SereinTheme.critical)
                }
            }

        case .special(.purgeRecoveryVault):
            Label("Permanent removal of the inventoried Serein Recovery vault", systemImage: "externaldrive.badge.xmark")
                .foregroundStyle(SereinTheme.critical)
        }
    }

    @ViewBuilder
    private func commandDetails(_ commands: [CommandSpec]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(
                commands.count == 1 ? "Fixed command — no shell" : "\(commands.count) fixed commands, run in order — no shell",
                systemImage: "terminal.fill"
            )
            .foregroundStyle(action.risk.color)

            if commands.contains(where: { $0.privileged }) {
                Label(
                    "macOS will ask for administrator authorisation. Serein never sees your password.",
                    systemImage: "key.fill"
                )
                .font(.caption)
                .foregroundStyle(SereinTheme.critical)
            }

            ForEach(Array(commands.enumerated()), id: \.offset) { _, command in
                Text(command.privileged ? "sudo \(command.preview)" : command.preview)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
            }

            ForEach(
                plannedAction.guardTargets.filter { $0.rule.label == "Command executable" },
                id: \.id
            ) { executable in
                Text("Executable: \(executable.path)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
    }
}
