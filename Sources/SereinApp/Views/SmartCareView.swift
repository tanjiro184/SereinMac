import SwiftUI

struct SmartCareView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(alignment: .top) {
                        SectionHeader(
                            eyebrow: "SAFE BY DEFAULT",
                            title: "Smart Care",
                            subtitle: "Review \(ActionCatalog.standard.count) standard modules locally. Sensitive and critical actions are never included here."
                        )
                        Spacer()
                        Button {
                            state.smartScan()
                        } label: {
                            Label(state.isScanning ? "Scanning…" : "Scan again", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(state.isScanning)
                    }

                    if state.isScanning {
                        scanProgress
                    }

                    summaryStrip
                    results
                }
                .padding(30)
                .padding(.bottom, 86)
            }

            actionBar
        }
        .navigationTitle("Smart Care")
    }

    private var scanProgress: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(state.currentActivity).font(.callout.weight(.semibold))
                Spacer()
                Text(state.scanProgress, format: .percent.precision(.fractionLength(0)))
                    .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
            }
            ProgressView(value: state.scanProgress)
                .tint(SereinTheme.teal)
        }
        .sereinCard(padding: 15)
    }

    private var summaryStrip: some View {
        HStack(spacing: 0) {
            summaryMetric("\(state.scanResults.count)", "reviewed", "checkmark.seal.fill", SereinTheme.ice)
            Divider().frame(height: 42)
            summaryMetric("\(state.readyResultCount)", "with candidates", "archivebox.fill", SereinTheme.teal)
            Divider().frame(height: 42)
            summaryMetric(ByteCountFormatter.serein.string(fromByteCount: state.selectedStandardBytes), "standard estimate", "internaldrive.fill", SereinTheme.violet)
            Divider().frame(height: 42)
            summaryMetric(state.dryRun ? "On" : "Off", "simulation", "eye.fill", state.dryRun ? SereinTheme.success : SereinTheme.warning)
        }
        .frame(maxWidth: .infinity)
        .sereinCard(padding: 16)
    }

    private func summaryMetric(_ value: String, _ label: String, _ icon: String, _ color: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 1) {
                Text(value).font(.headline.monospacedDigit())
                Text(label).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
    }

    @ViewBuilder
    private var results: some View {
        if state.scanResults.isEmpty && !state.isScanning {
            VStack(spacing: 14) {
                Image(systemName: "sparkles.rectangle.stack")
                    .font(.system(size: 44)).foregroundStyle(SereinTheme.teal)
                Text("Nothing has been scanned yet").font(.title3.bold())
                Text("Smart Scan is read-only. It builds a reviewable plan before any operation is offered.")
                    .foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
                Button("Start Smart Scan") { state.smartScan() }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 70)
            .sereinCard()
        } else {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(MaintenanceCategory.allCases) { category in
                    let categoryActions = state.actions.filter {
                        $0.category == category && $0.risk == .standard && state.scanResults[$0.id] != nil
                    }
                    if !categoryActions.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label(category.title, systemImage: category.icon)
                                    .font(.headline).foregroundStyle(category.color)
                                Spacer()
                                Text("\(categoryActions.count)")
                                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            ForEach(categoryActions) { action in
                                SmartResultRow(action: action)
                            }
                        }
                        .sereinCard(padding: 14)
                    }
                }
            }
        }
    }

    private var actionBar: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(state.selectedStandardActions.count) standard selected")
                    .font(.headline.monospacedDigit())
                Text(state.dryRun ? "Simulation will make no changes" : "Recoverable items move to Serein Recovery")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("Simulation", isOn: $state.dryRun)
                .toggleStyle(.switch)
                .help("When enabled, Serein calculates the plan without moving or changing anything.")
            Button("Review all modules") { state.selectedPage = .library }
                .buttonStyle(.bordered)
                .controlSize(.large)
            Button {
                state.requestExecution(for: state.selectedStandardActions)
            } label: {
                Label(state.dryRun ? "Run simulation" : "Review & stage", systemImage: state.dryRun ? "eye.fill" : "archivebox.fill")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(state.selectedStandardActions.isEmpty || state.isExecuting)
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 15)
        .background(.regularMaterial)
        .overlay(alignment: .top) { Divider() }
    }
}

private struct SmartResultRow: View {
    @EnvironmentObject private var state: AppState
    let action: MaintenanceAction

    private var result: ActionScanResult? { state.scanResults[action.id] }

    var body: some View {
        HStack(spacing: 12) {
            Button {
                state.toggle(action)
            } label: {
                Image(systemName: state.selectedActionIDs.contains(action.id) ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(state.selectedActionIDs.contains(action.id) ? SereinTheme.teal : Color.secondary)
            }
            .buttonStyle(.plain)

            CategoryIcon(category: action.category, icon: action.icon, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(action.title).font(.callout.weight(.semibold))
                Text(result?.summary ?? action.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                if let sample = result?.samplePaths.first {
                    Text(sample.replacingOccurrences(
                        of: FileManager.default.homeDirectoryForCurrentUser.path,
                        with: "~"
                    ))
                    .font(.caption2.monospaced())
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .help(sample)
                }
            }
            Spacer()
            if let result, result.candidateBytes > 0 {
                Text(ByteCountFormatter.serein.string(fromByteCount: result.candidateBytes))
                    .font(.callout.weight(.semibold).monospacedDigit())
            }
            statusIcon
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var statusIcon: some View {
        switch result?.status {
        case .ready: Image(systemName: "archivebox.fill").foregroundStyle(SereinTheme.teal)
        case .permissionDenied: Image(systemName: "lock.fill").foregroundStyle(SereinTheme.warning)
        case .unavailable: Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
        case .failed: Image(systemName: "xmark.octagon.fill").foregroundStyle(SereinTheme.critical)
        default: Image(systemName: "checkmark.circle").foregroundStyle(.secondary)
        }
    }
}
