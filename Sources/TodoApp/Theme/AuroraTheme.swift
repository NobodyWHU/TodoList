import SwiftUI

public enum AppearanceMode: String, CaseIterable, Identifiable {
    case dark
    case light
    case system

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .dark: return "深色极光"
        case .light: return "浅色钛银"
        case .system: return "跟随系统"
        }
    }

    public var icon: String {
        switch self {
        case .dark: return "moon.stars.fill"
        case .light: return "sun.max.fill"
        case .system: return "circle.lefthalf.filled"
        }
    }

    public var preferredColorScheme: ColorScheme? {
        switch self {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }
}

public struct AuroraPalette {
    public let isDark: Bool

    public init(colorScheme: ColorScheme) {
        self.isDark = (colorScheme == .dark)
    }

    public var baseBackground: Color {
        isDark ? Color(hex: "#0F111A") : Color(hex: "#EEF2F9")
    }

    public var sidebarSurface: Color {
        isDark ? Color(hex: "#161826").opacity(0.76) : Color.white.opacity(0.74)
    }

    public var panelSurface: Color {
        isDark ? Color(hex: "#121420").opacity(0.70) : Color(hex: "#F8FAFF").opacity(0.78)
    }

    public var detailSurface: Color {
        isDark ? Color(hex: "#181A2A").opacity(0.80) : Color.white.opacity(0.86)
    }

    public var cardFill: Color {
        isDark ? Color.white.opacity(0.055) : Color.white.opacity(0.88)
    }

    public var cardHoverFill: Color {
        isDark ? Color.white.opacity(0.095) : Color.white.opacity(0.98)
    }

    public var border: Color {
        isDark ? Color.white.opacity(0.11) : Color(hex: "#0F172A").opacity(0.09)
    }

    public var accentBorder: Color {
        isDark ? Color(hex: "#C084FC").opacity(0.55) : Color(hex: "#7C3AED").opacity(0.45)
    }

    public var primaryText: Color {
        isDark ? Color(hex: "#F8FAFC") : Color(hex: "#0F172A")
    }

    public var secondaryText: Color {
        isDark ? Color(hex: "#A5B4FC").opacity(0.86) : Color(hex: "#64748B")
    }

    public var mutedText: Color {
        isDark ? Color(hex: "#94A3B8").opacity(0.75) : Color(hex: "#64748B").opacity(0.82)
    }

    public var accent: Color {
        isDark ? Color(hex: "#C084FC") : Color(hex: "#7C3AED")
    }

    public var accentSecondary: Color {
        isDark ? Color(hex: "#2DD4BF") : Color(hex: "#0EA5E9")
    }

    public var accentSoft: Color {
        isDark ? Color(hex: "#C084FC").opacity(0.18) : Color(hex: "#7C3AED").opacity(0.12)
    }

    public var danger: Color {
        isDark ? Color(hex: "#FB7185") : Color(hex: "#E11D48")
    }

    public var warning: Color {
        isDark ? Color(hex: "#FACC15") : Color(hex: "#D97706")
    }

    public var success: Color {
        isDark ? Color(hex: "#2DD4BF") : Color(hex: "#059669")
    }

    public var accentGradient: LinearGradient {
        LinearGradient(
            colors: [accent, accentSecondary],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    public var activeCardGradient: LinearGradient {
        LinearGradient(
            colors: isDark
                ? [Color(hex: "#A855F7").opacity(0.24), Color(hex: "#2DD4BF").opacity(0.18)]
                : [Color(hex: "#7C3AED").opacity(0.11), Color(hex: "#0EA5E9").opacity(0.10)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public func priorityColor(_ priority: Int) -> Color {
        switch priority {
        case 3: return danger
        case 2: return warning
        case 1: return accentSecondary
        default: return mutedText
        }
    }
}

public struct AuroraBackgroundView: View {
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        let palette = AuroraPalette(colorScheme: colorScheme)
        ZStack {
            palette.baseBackground

            // Top-left Aurora Violet Glow
            RadialGradient(
                colors: [
                    Color(hex: "#A855F7").opacity(palette.isDark ? 0.24 : 0.14),
                    Color.clear
                ],
                center: UnitPoint(x: 0.12, y: 0.08),
                startRadius: 20,
                endRadius: 460
            )

            // Bottom-right Aurora Teal Glow
            RadialGradient(
                colors: [
                    Color(hex: palette.isDark ? "#2DD4BF" : "#0EA5E9").opacity(palette.isDark ? 0.19 : 0.14),
                    Color.clear
                ],
                center: UnitPoint(x: 0.88, y: 0.86),
                startRadius: 20,
                endRadius: 480
            )

            // Mid-top Aurora Cobalt Glow
            RadialGradient(
                colors: [
                    Color(hex: "#3B82F6").opacity(palette.isDark ? 0.14 : 0.09),
                    Color.clear
                ],
                center: UnitPoint(x: 0.58, y: 0.14),
                startRadius: 10,
                endRadius: 380
            )
        }
        .ignoresSafeArea()
    }
}

public struct AuroraProgressBar: View {
    let ratio: Double
    @Environment(\.colorScheme) private var colorScheme

    public var body: some View {
        let palette = AuroraPalette(colorScheme: colorScheme)
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(palette.isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.07))

                Capsule()
                    .fill(palette.accentGradient)
                    .frame(width: max(ratio > 0 ? 8 : 0, geo.size.width * min(max(ratio, 0), 1)))
                    .shadow(color: palette.accent.opacity(palette.isDark ? 0.55 : 0.25), radius: 5, x: 0, y: 0)
                    .animation(.spring(response: 0.35, dampingFraction: 0.78), value: ratio)
            }
        }
        .frame(height: 6)
    }
}

public struct AuroraCheckbox: View {
    let isChecked: Bool
    let tint: Color
    let size: CGFloat
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    public init(isChecked: Bool, tint: Color, size: CGFloat = 18, action: @escaping () -> Void) {
        self.isChecked = isChecked
        self.tint = tint
        self.size = size
        self.action = action
    }

    public var body: some View {
        let palette = AuroraPalette(colorScheme: colorScheme)
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(isChecked ? palette.success : (isHovered ? tint.opacity(0.16) : Color.clear))
                    .frame(width: size, height: size)

                Circle()
                    .strokeBorder(isChecked ? palette.success : tint.opacity(isHovered ? 1.0 : 0.78), lineWidth: 1.6)
                    .frame(width: size, height: size)

                if isChecked {
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.55, weight: .bold))
                        .foregroundStyle(palette.isDark ? Color(hex: "#041315") : Color.white)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .shadow(color: isChecked ? palette.success.opacity(0.45) : .clear, radius: 5)
            .scaleEffect(isChecked ? 1.0 : (isHovered ? 1.08 : 1.0))
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: isChecked)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (168, 85, 247)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

public enum AuroraSwatches {
    public static let listColors: [(name: String, hex: String)] = [
        ("极光紫", "#A855F7"),
        ("极光青", "#2DD4BF"),
        ("冰海蓝", "#38BDF8"),
        ("星云靛", "#6366F1"),
        ("珊瑚粉", "#FB7185"),
        ("琥珀金", "#F59E0B"),
        ("翠光绿", "#34D399"),
        ("钛雾银", "#94A3B8")
    ]

    public static let listIcons: [String] = [
        "cpu.fill", "sparkles", "briefcase.fill", "bolt.fill",
        "folder.fill", "bookmark.fill", "star.fill", "flame.fill",
        "house.fill", "cart.fill", "book.fill", "terminal.fill",
        "heart.fill", "airplane", "music.note", "flag.fill"
    ]
}
