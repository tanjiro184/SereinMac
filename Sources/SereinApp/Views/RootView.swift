import SwiftUI

struct RootView: View {
    @EnvironmentObject private var state: AppState
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    var body: some View {
        ZStack {
            AuroraBackground()
            NavigationSplitView(columnVisibility: $columnVisibility) {
                SidebarView()
                    .navigationSplitViewColumnWidth(min: 210, ideal: 238, max: 270)
            } detail: {
                page
            }
            .navigationSplitViewStyle(.balanced)

            VStack {
                Spacer()
                if let message = state.lastError {
                    ToastView(message: message, isError: true) { state.lastError = nil }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if let message = state.lastSuccess {
                    ToastView(message: message, isError: false) { state.lastSuccess = nil }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(22)
            .animation(.spring(response: 0.35, dampingFraction: 0.82), value: state.lastError)
            .animation(.spring(response: 0.35, dampingFraction: 0.82), value: state.lastSuccess)
        }
        .sheet(isPresented: $state.showExecutionConfirmation, onDismiss: state.clearPendingExecution) {
            ExecutionConfirmationView()
                .environmentObject(state)
        }
    }

    @ViewBuilder
    private var page: some View {
        switch state.selectedPage {
        case .dashboard: DashboardView()
        case .smartCare: SmartCareView()
        case .library: ActionLibraryView()
        case .history: HistoryView()
        case .safety: SafetyCenterView()
        case .settings: SettingsView()
        }
    }
}

private struct SidebarView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        List(selection: $state.selectedPage) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(LinearGradient(colors: [SereinTheme.teal, SereinTheme.violet], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image(systemName: "scope")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Serein").font(.title3.bold())
                    Text("Care, with clarity").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 10)

            Section("CARE") {
                sidebarRow(.dashboard)
                sidebarRow(.smartCare)
                sidebarRow(.library)
            }

            Section("TRUST") {
                sidebarRow(.history)
                sidebarRow(.safety)
            }

            Section {
                sidebarRow(.settings)
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Circle()
                            .fill(state.protectedAccessDetected ? SereinTheme.success : SereinTheme.warning)
                            .frame(width: 8, height: 8)
                        Text(state.protectedAccessDetected ? "Protected access detected" : "Limited access probe")
                            .font(.caption.weight(.semibold))
                    }
                    Text("No telemetry · Local engine")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(.ultraThinMaterial)
    }

    private func sidebarRow(_ page: NavigationPage) -> some View {
        Label(page.title, systemImage: page.icon)
            .tag(page)
            .padding(.vertical, 3)
    }
}

private struct ToastView: View {
    let message: String
    let isError: Bool
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? SereinTheme.critical : SereinTheme.success)
            Text(message).font(.callout.weight(.medium))
            Button(action: dismiss) {
                Image(systemName: "xmark").font(.caption.bold())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.12)))
        .shadow(radius: 18, y: 8)
    }
}
