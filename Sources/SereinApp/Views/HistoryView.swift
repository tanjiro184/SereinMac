import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top) {
                    SectionHeader(
                        eyebrow: "AUDITABLE & REVERSIBLE",
                        title: "Recovery & History",
                        subtitle: "Each local run records its plan ID, modules, counters, notes, and a write-ahead Recovery manifest whenever files move."
                    )
                    Spacer()
                    Button {
                        state.revealRecovery()
                    } label: {
                        Label("Reveal Recovery", systemImage: "folder.fill")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                }

                metrics

                if state.history.isEmpty {
                    emptyState
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(state.history) { outcome in
                            HistoryCard(outcome: outcome)
                        }
                    }
                }
            }
            .padding(30)
        }
        .navigationTitle("Recovery & History")
    }

    private var metrics: some View {
        HStack(spacing: 14) {
            historyMetric("\(state.history.count)", "recorded runs", "list.bullet.clipboard.fill", SereinTheme.ice)
            historyMetric("\(state.history.filter { $0.dryRun }.count)", "simulations", "eye.fill", SereinTheme.violet)
            historyMetric("\(state.history.filter { $0.manifestPath != nil }.count)", "recovery manifests", "archivebox.fill", SereinTheme.success)
            historyMetric(
                ByteCountFormatter.serein.string(fromByteCount: state.history.reduce(0) { $0 + $1.stagedBytes }),
                "staged in Recovery", "internaldrive.fill", SereinTheme.teal
            )
        }
    }

    private func historyMetric(_ value: String, _ label: String, _ icon: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Image(systemName: icon).font(.title3).foregroundStyle(color)
            Text(value).font(.title3.bold().monospacedDigit())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sereinCard(padding: 16)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "archivebox.circle")
                .font(.system(size: 48)).foregroundStyle(SereinTheme.teal)
            Text("Recovery is empty").font(.title3.bold())
            Text("Run a simulation or stage a recoverable action. Serein will keep a local, versioned manifest here.")
                .foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 460)
            Button("Go to Smart Care") { state.selectedPage = .smartCare }
                .buttonStyle(PrimaryButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 70)
        .sereinCard()
    }
}

private struct HistoryCard: View {
    @EnvironmentObject private var state: AppState
    let outcome: ExecutionOutcome
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(color)
                    .frame(width: 44, height: 44)
                    .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(title).font(.headline)
                        Text("· \(outcome.completedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    Text(summary)
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(ByteCountFormatter.serein.string(fromByteCount: displayBytes))
                    .font(.headline.monospacedDigit())
                if outcome.manifestPath != nil {
                    Button("Restore") { state.restore(outcome) }
                        .buttonStyle(.borderedProminent)
                        .tint(SereinTheme.success)
                        .disabled(state.isExecuting)
                }
                Button {
                    expanded.toggle()
                } label: {
                    Image(systemName: expanded ? "chevron.up.circle.fill" : "chevron.down.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }

            if expanded {
                Divider()
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(Array(outcome.notes.enumerated()), id: \.offset) { _, note in
                        Label(note, systemImage: "text.bubble.fill")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if let path = outcome.manifestPath {
                        Label(path.replacingOccurrences(of: FileManager.default.homeDirectoryForCurrentUser.path, with: "~"), systemImage: "doc.text.fill")
                            .font(.caption.monospaced()).foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    Label("Plan \(outcome.planID.uuidString)", systemImage: "fingerprint")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
        }
        .sereinCard(padding: 16)
    }

    private var title: String {
        if outcome.dryRun { return "Simulation" }
        if outcome.permanentlyRemovedBytes > 0 { return "Critical purge" }
        if outcome.commandCount > 0, outcome.movedItems == 0 { return "Reviewed command" }
        return "Recovery staging run"
    }

    private var icon: String {
        if outcome.dryRun { return "eye.fill" }
        if outcome.permanentlyRemovedBytes > 0 { return "trash.slash.fill" }
        if outcome.commandCount > 0, outcome.movedItems == 0 { return "terminal.fill" }
        return "archivebox.fill"
    }

    private var color: Color {
        if outcome.dryRun { return SereinTheme.violet }
        if outcome.permanentlyRemovedBytes > 0 { return SereinTheme.critical }
        if outcome.commandCount > 0, outcome.movedItems == 0 { return SereinTheme.warning }
        return SereinTheme.success
    }

    private var displayBytes: Int64 {
        if outcome.dryRun { return outcome.plannedBytes }
        if outcome.permanentlyRemovedBytes > 0 { return outcome.permanentlyRemovedBytes }
        return outcome.stagedBytes
    }

    private var summary: String {
        if outcome.dryRun {
            return "\(outcome.actionIDs.count) modules · \(outcome.plannedItems) exact targets · local history only"
        }
        return "\(outcome.movedItems) staged · \(outcome.commandCount) commands · \(outcome.failedOperations) failed · \(outcome.skippedItems) skipped"
    }
}
