import SwiftUI

struct SafetyCenterView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                SectionHeader(
                    eyebrow: "ENGINEERED GUARDRAILS",
                    title: "Safety Center",
                    subtitle: "Risk is a property enforced by the engine and its tests — not a promise hidden in marketing copy."
                )

                riskGrid
                recoveryCard
                invariantGrid
                permissions
            }
            .padding(30)
        }
        .navigationTitle("Safety Center")
    }

    private var riskGrid: some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(RiskLevel.allCases) { risk in
                VStack(alignment: .leading, spacing: 13) {
                    HStack {
                        Image(systemName: risk.icon).font(.title2).foregroundStyle(risk.color)
                        Spacer()
                        Text("\(state.actions.filter { $0.risk == risk }.count)")
                            .font(.title3.bold().monospacedDigit()).foregroundStyle(risk.color)
                    }
                    Text(risk.title).font(.headline)
                    Text(risk.explanation).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if risk != .standard {
                        Label("\(risk.confirmationDelay)-second delay", systemImage: "timer")
                            .font(.caption.weight(.semibold)).foregroundStyle(risk.color)
                    } else {
                        Label("Eligible for Smart Scan", systemImage: "sparkles")
                            .font(.caption.weight(.semibold)).foregroundStyle(risk.color)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .sereinCard(padding: 17)
            }
        }
    }

    private var recoveryCard: some View {
        HStack(spacing: 20) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(LinearGradient(colors: [SereinTheme.teal.opacity(0.30), SereinTheme.violet.opacity(0.24)], startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: "archivebox.fill")
                    .font(.system(size: 42)).foregroundStyle(SereinTheme.teal)
            }
            .frame(width: 104, height: 104)
            VStack(alignment: .leading, spacing: 7) {
                Text("Serein Recovery").font(.title3.bold())
                Text("Standard file changes move into a versioned local vault. Each run records the original path, staged path, byte count, and action identifier.")
                    .foregroundStyle(.secondary)
                Text("Moved data still occupies disk space until you explicitly purge it.")
                    .font(.caption.weight(.semibold)).foregroundStyle(SereinTheme.warning)
            }
            Spacer()
            Button("Reveal in Finder") { state.revealRecovery() }
                .buttonStyle(.bordered).controlSize(.large)
        }
        .sereinCard(padding: 20)
    }

    private var invariantGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Non-negotiable engine rules").font(.title3.bold())
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 12)], spacing: 12) {
                invariant("No generic shell", "Commands use a fixed executable URL and argument vector — never sh -c.", "terminal.fill")
                invariant("Symlinks are not traversed", "A symlink target root is refused; nested links are fingerprinted as links and their descendants are never followed.", "link.badge.plus")
                invariant("Per-action path allowlist", "Every frozen target must remain under its catalogue PathRule; broad roots and Recovery descendants are rejected.", "point.3.connected.trianglepath.dotted")
                invariant("Whole-tree revalidation", "File identity, volume, size, timestamps, entry count, and a SHA-256 metadata digest are checked before every move.", "checkmark.seal.fill")
                invariant("Critical means standalone", "A critical module runs alone after Expert mode, an action-specific phrase, ten seconds, and device-owner authentication.", "hand.raised.fill")
                invariant("No telemetry", "Core scans and maintenance require no network and send no analytics.", "network.slash")
            }
        }
    }

    private func invariant(_ title: String, _ body: String, _ icon: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: icon).foregroundStyle(SereinTheme.teal).frame(width: 22)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.callout.weight(.semibold))
                Text(body).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sereinCard(padding: 14)
    }

    private var permissions: some View {
        HStack(spacing: 14) {
            Image(systemName: state.protectedAccessDetected ? "checkmark.shield.fill" : "lock.shield.fill")
                .font(.title2).foregroundStyle(state.protectedAccessDetected ? SereinTheme.success : SereinTheme.warning)
            VStack(alignment: .leading, spacing: 3) {
                Text(state.protectedAccessDetected ? "Protected-location access detected" : "Protected-location probe is limited").font(.headline)
                Text("This best-effort probe can be incomplete. Serein never changes macOS privacy databases; permission is granted and revoked only in System Settings.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Refresh") { state.refreshPermissions() }.buttonStyle(.bordered)
            if !state.protectedAccessDetected {
                Button("Open System Settings") { state.openFullDiskAccessSettings() }
                    .buttonStyle(.borderedProminent).tint(SereinTheme.warning)
            }
        }
        .sereinCard(padding: 16)
    }
}
