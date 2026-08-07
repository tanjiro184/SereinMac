import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var state: AppState

    private let columns = [GridItem(.adaptive(minimum: 190), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                hero
                permissionBanner
                categoryGrid
                recentActivity
            }
            .padding(30)
        }
        .background(Color.clear)
        .navigationTitle("Overview")
        .toolbar {
            ToolbarItem {
                Button {
                    state.refreshPermissions()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            SectionHeader(
                eyebrow: "PRIVATE BY DESIGN",
                title: "Your Mac, clearly understood.",
                subtitle: "Serein turns maintenance into an inspectable plan — never a leap of faith."
            )
            Spacer()
            Label("100% local", systemImage: "lock.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(SereinTheme.teal)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(SereinTheme.teal.opacity(0.11), in: Capsule())
        }
    }

    private var hero: some View {
        HStack(spacing: 26) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.09), lineWidth: 14)
                Circle()
                    .trim(from: 0, to: min(1, Double(state.scanResults.count) / Double(max(1, ActionCatalog.standard.count))))
                    .stroke(
                        AngularGradient(colors: [SereinTheme.teal, SereinTheme.ice, SereinTheme.violet, SereinTheme.teal], center: .center),
                        style: StrokeStyle(lineWidth: 14, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.5, dampingFraction: 0.82), value: state.scanResults.count)
                VStack(spacing: 3) {
                    Text("\(state.scanResults.count)")
                        .font(.system(size: 38, weight: .bold, design: .rounded).monospacedDigit())
                    Text("of \(ActionCatalog.standard.count) reviewed")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 166, height: 166)

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(state.scanResults.isEmpty ? "Begin with a trustworthy baseline" : "Your local picture is taking shape")
                        .font(.title2.bold())
                    Text(state.scanResults.isEmpty
                         ? "\(ActionCatalog.standard.count) standard modules inspect storage, caches, system settings, network, development tools, and system signals. Sensitive actions stay out of Smart Scan."
                         : "\(state.readyResultCount) modules found recoverable candidates. Nothing changes until you approve a reviewed plan.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 11) {
                    Button {
                        state.selectedPage = .smartCare
                        state.smartScan()
                    } label: {
                        Label(state.isScanning ? "Scanning…" : "Start Smart Scan", systemImage: "sparkles")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(state.isScanning)

                    Button {
                        state.selectedPage = .library
                    } label: {
                        Label("Explore all \(ActionCatalog.all.count)", systemImage: "square.stack.3d.up")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .leading, spacing: 16) {
                MetricPill(value: "\(ActionCatalog.standard.count)", label: "standard", icon: "checkmark.circle.fill", color: SereinTheme.teal)
                MetricPill(value: "10", label: "use with care", icon: "exclamationmark.triangle.fill", color: SereinTheme.warning)
                MetricPill(value: "2", label: "extreme caution", icon: "exclamationmark.octagon.fill", color: SereinTheme.critical)
            }
            .padding(.leading, 22)
            .overlay(alignment: .leading) {
                Rectangle().fill(Color.white.opacity(0.10)).frame(width: 1)
            }
        }
        .sereinCard(padding: 24)
    }

    @ViewBuilder
    private var permissionBanner: some View {
        if !state.protectedAccessDetected {
            HStack(spacing: 14) {
                Image(systemName: "lock.trianglebadge.exclamationmark.fill")
                    .font(.title2)
                    .foregroundStyle(SereinTheme.warning)
                    .frame(width: 44, height: 44)
                    .background(SereinTheme.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Some protected locations are currently hidden").font(.headline)
                    Text("The protected-location probe did not confirm access. Serein still works in limited mode; grant Full Disk Access only if you want Mail, Messages, and protected browser locations included.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Open Settings") { state.openFullDiskAccessSettings() }
                    .buttonStyle(.borderedProminent)
                    .tint(SereinTheme.warning)
            }
            .sereinCard(padding: 16)
        }
    }

    private var categoryGrid: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("Explore by focus").font(.title3.bold())
                Spacer()
                Button("View library") { state.selectedPage = .library }
                    .buttonStyle(.link)
            }
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(MaintenanceCategory.allCases) { category in
                    Button {
                        state.categoryFilter = category
                        state.riskFilter = nil
                        state.selectedPage = .library
                    } label: {
                        HStack(spacing: 12) {
                            CategoryIcon(category: category, icon: category.icon)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(category.title).font(.headline)
                                Text("\(state.actions.filter { $0.category == category }.count) modules")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.bold()).foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .sereinCard(padding: 14)
                }
            }
        }
    }

    private var recentActivity: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Recent activity").font(.title3.bold())
                Spacer()
                if !state.history.isEmpty {
                    Button("Open history") { state.selectedPage = .history }.buttonStyle(.link)
                }
            }
            if let outcome = state.history.first {
                HStack(spacing: 14) {
                    Image(systemName: outcome.dryRun ? "eye.fill" : (outcome.permanentlyRemovedBytes > 0 ? "trash.slash.fill" : "archivebox.fill"))
                        .foregroundStyle(outcome.dryRun ? SereinTheme.ice : (outcome.permanentlyRemovedBytes > 0 ? SereinTheme.critical : SereinTheme.success))
                        .frame(width: 42, height: 42)
                        .background((outcome.dryRun ? SereinTheme.ice : (outcome.permanentlyRemovedBytes > 0 ? SereinTheme.critical : SereinTheme.success)).opacity(0.11), in: RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(outcome.dryRun ? "Simulation" : (outcome.permanentlyRemovedBytes > 0 ? "Critical purge" : "Reviewed run")).font(.headline)
                        Text("\(outcome.actionIDs.count) modules · \(outcome.plannedItems) planned targets · \(outcome.completedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if outcome.manifestPath != nil {
                        Label("Restorable", systemImage: "arrow.uturn.backward.circle.fill")
                            .font(.caption.weight(.semibold)).foregroundStyle(SereinTheme.success)
                    }
                }
                .sereinCard(padding: 15)
            } else {
                HStack(spacing: 12) {
                    Image(systemName: "clock.badge.questionmark").font(.title2).foregroundStyle(.secondary)
                    Text("Your scans, simulations, recovery manifests, and restorations will appear here.")
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .sereinCard(padding: 16)
            }
        }
    }
}
