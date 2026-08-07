import SwiftUI

struct ActionLibraryView: View {
    @EnvironmentObject private var state: AppState
    private let columns = [GridItem(.adaptive(minimum: 310), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top) {
                    SectionHeader(
                        eyebrow: "\(ActionCatalog.all.count) TRANSPARENT MODULES",
                        title: "Action Library",
                        subtitle: "Every action explains its target, risk, reversibility, and required permission before you select it."
                    )
                    Spacer()
                    HStack(spacing: 8) {
                        Button("Clear") { state.clearSelection() }
                            .buttonStyle(.bordered)
                        Button("Select \(ActionCatalog.standard.count) standard") { state.selectAllStandard() }
                            .buttonStyle(.borderedProminent)
                            .tint(SereinTheme.teal)
                    }
                }

                filters

                HStack {
                    Text("\(state.filteredActions.count) modules")
                        .font(.headline.monospacedDigit())
                    Text("·").foregroundStyle(.tertiary)
                    Text("\(state.selectedActionIDs.count) selected")
                        .foregroundStyle(.secondary)
                    Spacer()
                    RiskBadge(risk: .standard)
                    RiskBadge(risk: .sensitive)
                    RiskBadge(risk: .critical)
                }

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(state.filteredActions) { action in
                        ActionCard(action: action)
                    }
                }
                .animation(.easeInOut(duration: 0.18), value: state.filteredActions.map(\.id))
            }
            .padding(30)
            .padding(.bottom, 90)
        }
        .safeAreaInset(edge: .bottom) { selectionBar }
        .navigationTitle("Action Library")
        .task { state.refreshPreferenceStates() }
    }

    private var filters: some View {
        HStack(spacing: 10) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search modules, effects, or tools", text: $state.searchText)
                    .textFieldStyle(.plain)
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.white.opacity(0.10)))

            Picker("Category", selection: $state.categoryFilter) {
                Text("All categories").tag(MaintenanceCategory?.none)
                ForEach(MaintenanceCategory.allCases) { category in
                    Text(category.title).tag(Optional(category))
                }
            }
            .frame(width: 180)

            Picker("Risk", selection: $state.riskFilter) {
                Text("All risk levels").tag(RiskLevel?.none)
                ForEach(RiskLevel.allCases) { risk in
                    Text(risk.title).tag(Optional(risk))
                }
            }
            .frame(width: 170)

            if state.categoryFilter != nil || state.riskFilter != nil || !state.searchText.isEmpty {
                Button {
                    state.categoryFilter = nil
                    state.riskFilter = nil
                    state.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Clear filters")
            }
        }
    }

    private var selectionBar: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 7) {
                    Text("\(state.selectedActionIDs.count) selected").font(.headline.monospacedDigit())
                    RiskBadge(risk: state.maximumSelectedRisk)
                }
                Text(ByteCountFormatter.serein.string(fromByteCount: state.selectedBytes) + " currently estimated")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("Simulation", isOn: $state.dryRun).toggleStyle(.switch)
            Button("Scan selection") { state.scanSelection() }
                .buttonStyle(.bordered).controlSize(.large)
                .disabled(state.selectedActionIDs.isEmpty || state.isScanning)
            Button {
                state.requestExecution(for: state.selectedActions)
            } label: {
                Label(state.dryRun ? "Simulate plan" : "Review plan", systemImage: state.dryRun ? "eye.fill" : "checkmark.shield.fill")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(state.selectedActionIDs.isEmpty || state.isExecuting)
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 14)
        .background(.regularMaterial)
        .overlay(alignment: .top) { Divider() }
    }
}

private struct ActionCard: View {
    @EnvironmentObject private var state: AppState
    let action: MaintenanceAction
    @State private var hovered = false

    private var selected: Bool { state.selectedActionIDs.contains(action.id) }
    private var result: ActionScanResult? { state.scanResults[action.id] }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            selectionButton
            // Le sélecteur de valeur vit hors du bouton de sélection : imbriqué
            // dedans, ses clics seraient absorbés par le bouton parent.
            if case .preference(let spec) = action.operation {
                preferenceControl(spec)
            }
        }
        .sereinCard(padding: 16)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(selected ? action.risk.color.opacity(0.75) : (hovered ? action.category.color.opacity(0.35) : .clear), lineWidth: selected ? 1.5 : 1)
        )
        .scaleEffect(hovered ? 1.006 : 1)
        .onHover { hovered = $0 }
        .animation(.spring(response: 0.25, dampingFraction: 0.80), value: hovered)
        .animation(.easeInOut(duration: 0.16), value: selected)
    }

    @ViewBuilder
    private func preferenceControl(_ spec: PreferenceSpec) -> some View {
        let binding = Binding<String>(
            get: { state.preferenceSelection(for: action) ?? spec.fallbackOptionID },
            set: { state.selectPreference(action, optionID: $0) }
        )

        HStack(spacing: 10) {
            Label("Value to apply", systemImage: "slider.horizontal.3")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            switch spec.style {
            case .toggle:
                Picker("", selection: binding) {
                    ForEach(spec.options) { option in
                        Text(option.label).tag(option.id)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 190)

            case .choice:
                Picker("", selection: binding) {
                    ForEach(spec.options) { option in
                        Text(option.label).tag(option.id)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(maxWidth: 190)
            }
        }
        .disabled(state.isExecuting)
    }

    private var selectionButton: some View {
        Button {
            state.toggle(action)
        } label: {
            VStack(alignment: .leading, spacing: 13) {
                HStack(alignment: .top) {
                    CategoryIcon(category: action.category, icon: action.icon, size: 42)
                    Spacer()
                    RiskBadge(risk: action.risk)
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(selected ? action.risk.color : Color.secondary.opacity(0.65))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(action.title).font(.headline)
                    Text(action.subtitle).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                }

                Text(action.details)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let sample = result?.samplePaths.first {
                    Label(abbreviated(sample), systemImage: "scope")
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .help(sample)
                }

                Divider().opacity(0.5)

                HStack(spacing: 10) {
                    operationLabel
                    if action.requiresFullDiskAccess {
                        Label("Full Disk Access", systemImage: "lock.fill")
                            .foregroundStyle(state.protectedAccessDetected ? SereinTheme.success : SereinTheme.warning)
                    }
                    if action.operation.requiresAdministrator {
                        Label("Administrator", systemImage: "key.fill")
                            .foregroundStyle(SereinTheme.warning)
                            .help("macOS will ask for your password in its own window. Serein never sees it.")
                    }
                    Spacer()
                    if let result, result.candidateBytes > 0 {
                        Text(ByteCountFormatter.serein.string(fromByteCount: result.candidateBytes) + " to stage")
                            .font(.caption.weight(.bold).monospacedDigit())
                    } else if let result, result.observedBytes > 0 {
                        Text(ByteCountFormatter.serein.string(fromByteCount: result.observedBytes) + " observed")
                            .font(.caption.weight(.bold).monospacedDigit())
                    } else if let result {
                        Text(result.status == .unavailable ? "Unavailable" : "Reviewed")
                            .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                }
                .font(.caption2.weight(.semibold))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var operationLabel: some View {
        switch action.operation {
        case .inspect:
            Label("Read-only", systemImage: "eye.circle")
                .foregroundStyle(SereinTheme.ice)
        case .preference:
            Label("System setting", systemImage: "slider.horizontal.3")
                .foregroundStyle(SereinTheme.ice)
        default:
            Label(action.reversible ? "Recoverable" : "Not reversible", systemImage: action.reversible ? "arrow.uturn.backward.circle" : "xmark.shield")
                .foregroundStyle(action.reversible ? SereinTheme.success : action.risk.color)
        }
    }

    private func abbreviated(_ path: String) -> String {
        path.replacingOccurrences(
            of: FileManager.default.homeDirectoryForCurrentUser.path,
            with: "~"
        )
    }
}
