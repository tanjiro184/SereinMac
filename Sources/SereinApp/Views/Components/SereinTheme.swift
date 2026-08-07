import SwiftUI

enum SereinTheme {
    static let midnight = Color(red: 0.035, green: 0.067, blue: 0.125)
    static let deepBlue = Color(red: 0.05, green: 0.15, blue: 0.28)
    static let teal = Color(red: 0.16, green: 0.84, blue: 0.76)
    static let ice = Color(red: 0.45, green: 0.66, blue: 1.0)
    static let violet = Color(red: 0.53, green: 0.43, blue: 0.98)
    static let warning = Color(red: 1.0, green: 0.62, blue: 0.18)
    static let critical = Color(red: 1.0, green: 0.28, blue: 0.37)
    static let success = Color(red: 0.20, green: 0.78, blue: 0.52)
}

extension RiskLevel {
    var color: Color {
        switch self {
        case .standard: SereinTheme.teal
        case .sensitive: SereinTheme.warning
        case .critical: SereinTheme.critical
        }
    }

    var icon: String {
        switch self {
        case .standard: "checkmark.circle.fill"
        case .sensitive: "exclamationmark.triangle.fill"
        case .critical: "exclamationmark.octagon.fill"
        }
    }
}

extension MaintenanceCategory {
    var color: Color {
        switch self {
        case .insights: SereinTheme.ice
        case .system: SereinTheme.teal
        case .interface: Color.blue
        case .network: Color.mint
        case .browsers: Color.cyan
        case .communication: SereinTheme.violet
        case .development: Color.indigo
        case .creative: Color.pink
        case .privacy: SereinTheme.warning
        case .advanced: SereinTheme.critical
        }
    }
}

struct AuroraBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            (colorScheme == .dark ? SereinTheme.midnight : Color(nsColor: .windowBackgroundColor))
            RadialGradient(
                colors: [SereinTheme.teal.opacity(colorScheme == .dark ? 0.17 : 0.10), .clear],
                center: .topTrailing,
                startRadius: 30,
                endRadius: 640
            )
            RadialGradient(
                colors: [SereinTheme.violet.opacity(colorScheme == .dark ? 0.14 : 0.08), .clear],
                center: .bottomLeading,
                startRadius: 30,
                endRadius: 720
            )
        }
        .ignoresSafeArea()
    }
}

struct SereinCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.055) : Color.white.opacity(0.72))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(colorScheme == .dark ? 0.09 : 0.52), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.18 : 0.07), radius: 18, y: 8)
            )
    }
}

extension View {
    func sereinCard(padding: CGFloat = 18) -> some View {
        modifier(SereinCardModifier(padding: padding))
    }
}

struct RiskBadge: View {
    let risk: RiskLevel

    var body: some View {
        Label(risk.shortTitle, systemImage: risk.icon)
            .font(.caption.weight(.semibold))
            .foregroundStyle(risk.color)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(risk.color.opacity(0.12), in: Capsule())
            .accessibilityLabel("Risk level: \(risk.title)")
    }
}

struct CategoryIcon: View {
    let category: MaintenanceCategory
    let icon: String
    var size: CGFloat = 38

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.40, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                LinearGradient(
                    colors: [category.color, category.color.opacity(0.65)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
            )
            .shadow(color: category.color.opacity(0.25), radius: 8, y: 4)
    }
}

struct SectionHeader: View {
    let eyebrow: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(eyebrow.uppercased())
                .font(.caption.weight(.bold))
                .tracking(1.6)
                .foregroundStyle(SereinTheme.teal)
            Text(title)
                .font(.system(size: 32, weight: .bold, design: .rounded))
            Text(subtitle)
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(
                LinearGradient(
                    colors: [SereinTheme.teal, SereinTheme.ice],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                in: Capsule()
            )
            .shadow(color: SereinTheme.teal.opacity(configuration.isPressed ? 0.12 : 0.28), radius: 12, y: 6)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.spring(response: 0.24, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

struct MetricPill: View {
    let value: String
    let label: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(color)
                .frame(width: 30, height: 30)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(value).font(.headline.monospacedDigit())
                Text(label).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
