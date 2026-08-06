import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                SectionHeader(
                    eyebrow: "YOUR RULES",
                    title: "Settings",
                    subtitle: "Conservative defaults keep every consequential choice visible."
                )

                VStack(alignment: .leading, spacing: 17) {
                    settingRow(
                        icon: "eye.fill", color: SereinTheme.ice,
                        title: "Simulation by default",
                        subtitle: "Freeze and review exact targets without moving files or running maintenance commands. A local summary is added to History."
                    ) {
                        Toggle("", isOn: $state.dryRun).labelsHidden().toggleStyle(.switch)
                    }
                    Divider()
                    settingRow(
                        icon: "exclamationmark.octagon.fill", color: SereinTheme.critical,
                        title: "Enable critical actions",
                        subtitle: "Reveals the two irreversible modules. Each must run alone and still requires an action-specific phrase, ten-second delay, and device-owner authentication."
                    ) {
                        Toggle("", isOn: $state.criticalActionsEnabled).labelsHidden().toggleStyle(.switch)
                    }
                }
                .sereinCard(padding: 18)

                VStack(alignment: .leading, spacing: 15) {
                    Text("Privacy permissions").font(.title3.bold())
                    HStack(spacing: 13) {
                        Image(systemName: state.protectedAccessDetected ? "checkmark.shield.fill" : "lock.shield.fill")
                            .font(.title2).foregroundStyle(state.protectedAccessDetected ? SereinTheme.success : SereinTheme.warning)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(state.protectedAccessDetected ? "Protected-location access detected" : "Protected-location probe is limited").font(.headline)
                            Text("This is a best-effort readability probe, not proof that every protected path is accessible. Mail, Messages, Safari, and container data depend on macOS permissions.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Refresh") { state.refreshPermissions() }.buttonStyle(.bordered)
                        Button("System Settings") { state.openFullDiskAccessSettings() }.buttonStyle(.borderedProminent)
                    }
                }
                .sereinCard(padding: 18)

                VStack(alignment: .leading, spacing: 15) {
                    Text("Project").font(.title3.bold())
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Serein 0.1.0 technical preview").font(.headline)
                            Text("MIT licensed · Swift + SwiftUI · macOS 13+")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Link(destination: URL(string: "https://github.com/tanjiro184/SereinMac")!) {
                            Label("Source code", systemImage: "chevron.left.forwardslash.chevron.right")
                        }
                        .buttonStyle(.bordered)
                    }
                    Divider()
                    Text("No account, no subscription, no telemetry. Network access is optional and user-initiated for the GitHub project and releases page.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .sereinCard(padding: 18)
            }
            .padding(30)
        }
        .navigationTitle("Settings")
    }

    private func settingRow<Accessory: View>(
        icon: String, color: Color, title: String, subtitle: String,
        @ViewBuilder accessory: () -> Accessory
    ) -> some View {
        HStack(spacing: 13) {
            Image(systemName: icon).font(.title3).foregroundStyle(color)
                .frame(width: 38, height: 38)
                .background(color.opacity(0.11), in: RoundedRectangle(cornerRadius: 11))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            accessory()
        }
    }
}
