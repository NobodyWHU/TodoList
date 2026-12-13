import SwiftUI

public enum AppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case dark
    case light
    case system

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .dark: return "深色"
        case .light: return "浅色"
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

public enum ThemeCategory: String, CaseIterable, Identifiable, Sendable {
    case fresh
    case tech

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .fresh: return "自然小清新"
        case .tech: return "科技未来风"
        }
    }

    public var subtitle: String {
        switch self {
        case .fresh: return "清透治愈 · 选中自动切换明朗浅色"
        case .tech: return "光影未来 · 选中自动切换炫酷深色"
        }
    }
}

public enum AppThemeStyle: String, CaseIterable, Identifiable, Sendable {
    case aurora
    case obsidian
    case cyber
    case telemetry
    case solar
    case emerald
    case mint
    case sakura
    case seasalt
    case cream

    public var id: String { rawValue }

    public var category: ThemeCategory {
        switch self {
        case .mint, .sakura, .seasalt, .cream:
            return .fresh
        default:
            return .tech
        }
    }

    public var recommendedAppearance: AppearanceMode {
        category == .fresh ? .light : .dark
    }

    public static func styles(in category: ThemeCategory) -> [AppThemeStyle] {
        allCases.filter { $0.category == category }
    }

    public var name: String {
        switch self {
        case .aurora: return "极光钛金属"
        case .obsidian: return "深空液态玻璃"
        case .cyber: return "赛博霓虹终端"
        case .telemetry: return "精密航天仪表"
        case .solar: return "琥珀黑金"
        case .emerald: return "量子翡翠"
        case .mint: return "青提薄荷"
        case .sakura: return "樱花云雾"
        case .seasalt: return "海盐晴空"
        case .cream: return "奶杏手账"
        }
    }

    public var badgeCode: String {
        switch self {
        case .aurora: return "AURORA"
        case .obsidian: return "OBSIDIAN"
        case .cyber: return "CYBER HUD"
        case .telemetry: return "TELEMETRY"
        case .solar: return "SOLAR GOLD"
        case .emerald: return "EMERALD"
        case .mint: return "MINT"
        case .sakura: return "SAKURA"
        case .seasalt: return "SEA SALT"
        case .cream: return "CREAM"
        }
    }

    public var subtitle: String {
        switch self {
        case .aurora: return "紫青流光弥散 · 大圆角玻璃浮雕"
        case .obsidian: return "VisionOS 冰蓝曜石 · 空间磨砂"
        case .cyber: return "战术微网格底纹 · 电光青高对比线框"
        case .telemetry: return "Linear / Raycast 冷静工业碳灰"
        case .solar: return "深炭熔金暖光 · 深夜护眼质感"
        case .emerald: return "深墨星云底 · 量子翡翠青绿电光"
        case .mint: return "淡薄荷青提 · 夏日清爽呼吸感"
        case .sakura: return "淡樱暖白云雾 · 温柔蜜桃光晕"
        case .seasalt: return "海风冰蓝晴空 · 澄澈通透白纸"
        case .cream: return "燕麦奶杏纸感 · 治愈护眼手账风"
        }
    }

    public var cardCornerRadius: CGFloat {
        switch self {
        case .cyber: return 6
        case .telemetry: return 8
        case .obsidian: return 11
        case .aurora, .solar, .emerald: return 12
        case .mint, .sakura, .seasalt, .cream: return 14
        }
    }

    public var hasGridOverlay: Bool {
        self == .cyber
    }

    public var previewSwatches: [String] {
        switch self {
        case .aurora: return ["#0F111A", "#C084FC", "#2DD4BF", "#3B82F6"]
        case .obsidian: return ["#080C14", "#1E293B", "#38BDF8", "#818CF8"]
        case .cyber: return ["#04070D", "#00F0FF", "#FF2E97", "#00FF9D"]
        case .telemetry: return ["#101114", "#1E2129", "#6366F1", "#22C55E"]
        case .solar: return ["#120E0A", "#F59E0B", "#FB923C", "#FDE047"]
        case .emerald: return ["#071310", "#10B981", "#2DD4BF", "#34D399"]
        case .mint: return ["#F2FBF7", "#10B981", "#34D399", "#38BDF8"]
        case .sakura: return ["#FDF6F8", "#EC4899", "#F472B6", "#FB923C"]
        case .seasalt: return ["#F2F8FD", "#0EA5E9", "#38BDF8", "#818CF8"]
        case .cream: return ["#FBF8F3", "#D97706", "#F59E0B", "#65A30D"]
        }
    }
}

private struct AppThemeStyleKey: EnvironmentKey {
    static let defaultValue: AppThemeStyle = .aurora
}

private struct EnableAmbientGlowKey: EnvironmentKey {
    static let defaultValue: Bool = true
}

public extension EnvironmentValues {
    var appThemeStyle: AppThemeStyle {
        get { self[AppThemeStyleKey.self] }
        set { self[AppThemeStyleKey.self] = newValue }
    }

    var enableAmbientGlow: Bool {
        get { self[EnableAmbientGlowKey.self] }
        set { self[EnableAmbientGlowKey.self] = newValue }
    }
}

public struct AuroraPalette {
    public let style: AppThemeStyle
    public let isDark: Bool

    public init(style: AppThemeStyle = .aurora, colorScheme: ColorScheme) {
        self.style = style
        self.isDark = (colorScheme == .dark)
    }

    public var cornerRadius: CGFloat {
        style.cardCornerRadius
    }

    public var baseBackground: Color {
        switch (style, isDark) {
        case (.aurora, true): return Color(hex: "#0F111A")
        case (.aurora, false): return Color(hex: "#EEF2F9")
        case (.obsidian, true): return Color(hex: "#080C14")
        case (.obsidian, false): return Color(hex: "#ECF3FB")
        case (.cyber, true): return Color(hex: "#04070D")
        case (.cyber, false): return Color(hex: "#EAF7FA")
        case (.telemetry, true): return Color(hex: "#101114")
        case (.telemetry, false): return Color(hex: "#F3F4F6")
        case (.solar, true): return Color(hex: "#120E0A")
        case (.solar, false): return Color(hex: "#FAF5EE")
        case (.emerald, true): return Color(hex: "#071310")
        case (.emerald, false): return Color(hex: "#ECF8F4")
        case (.mint, true): return Color(hex: "#0D1915")
        case (.mint, false): return Color(hex: "#F2FBF7")
        case (.sakura, true): return Color(hex: "#1A1116")
        case (.sakura, false): return Color(hex: "#FDF6F8")
        case (.seasalt, true): return Color(hex: "#0C1622")
        case (.seasalt, false): return Color(hex: "#F2F8FD")
        case (.cream, true): return Color(hex: "#1A1510")
        case (.cream, false): return Color(hex: "#FBF8F3")
        }
    }

    public var sidebarSurface: Color {
        switch (style, isDark) {
        case (.aurora, true): return Color(hex: "#161826").opacity(0.76)
        case (.obsidian, true): return Color(hex: "#0F172A").opacity(0.74)
        case (.cyber, true): return Color(hex: "#070D17").opacity(0.88)
        case (.telemetry, true): return Color(hex: "#141519").opacity(0.95)
        case (.solar, true): return Color(hex: "#1B150E").opacity(0.82)
        case (.emerald, true): return Color(hex: "#0B1D18").opacity(0.80)
        case (.mint, true): return Color(hex: "#12231D").opacity(0.82)
        case (.sakura, true): return Color(hex: "#241720").opacity(0.82)
        case (.seasalt, true): return Color(hex: "#122030").opacity(0.82)
        case (.cream, true): return Color(hex: "#241E17").opacity(0.84)
        case (.cream, false): return Color(hex: "#FFFDF9").opacity(0.82)
        case (.sakura, false): return Color(hex: "#FFFBFD").opacity(0.80)
        case (_, false): return Color.white.opacity(0.78)
        }
    }

    public var panelSurface: Color {
        switch (style, isDark) {
        case (.aurora, true): return Color(hex: "#121420").opacity(0.70)
        case (.obsidian, true): return Color(hex: "#111928").opacity(0.68)
        case (.cyber, true): return Color(hex: "#08101C").opacity(0.84)
        case (.telemetry, true): return Color(hex: "#111216").opacity(0.92)
        case (.solar, true): return Color(hex: "#16110C").opacity(0.76)
        case (.emerald, true): return Color(hex: "#091814").opacity(0.74)
        case (.mint, true): return Color(hex: "#0F1D18").opacity(0.76)
        case (.sakura, true): return Color(hex: "#1E131A").opacity(0.76)
        case (.seasalt, true): return Color(hex: "#0F1B29").opacity(0.76)
        case (.cream, true): return Color(hex: "#1E1913").opacity(0.78)
        case (.cream, false): return Color(hex: "#FCF9F4").opacity(0.68)
        case (_, false): return Color.white.opacity(0.60)
        }
    }

    public var detailSurface: Color {
        switch (style, isDark) {
        case (.aurora, true): return Color(hex: "#181A2A").opacity(0.80)
        case (.obsidian, true): return Color(hex: "#0D1422").opacity(0.80)
        case (.cyber, true): return Color(hex: "#060B14").opacity(0.90)
        case (.telemetry, true): return Color(hex: "#14151A").opacity(0.96)
        case (.solar, true): return Color(hex: "#1D1710").opacity(0.85)
        case (.emerald, true): return Color(hex: "#0D201B").opacity(0.84)
        case (.mint, true): return Color(hex: "#13261F").opacity(0.84)
        case (.sakura, true): return Color(hex: "#261822").opacity(0.84)
        case (.seasalt, true): return Color(hex: "#132234").opacity(0.84)
        case (.cream, true): return Color(hex: "#261F18").opacity(0.86)
        case (.cream, false): return Color(hex: "#FFFDF9").opacity(0.90)
        case (_, false): return Color.white.opacity(0.88)
        }
    }

    public var cardFill: Color {
        switch (style, isDark) {
        case (.cyber, true): return Color(hex: "#00F0FF").opacity(0.05)
        case (.telemetry, true): return Color(hex: "#181A20")
        case (.obsidian, true): return Color(hex: "#1E293B").opacity(0.46)
        case (.solar, true): return Color(hex: "#F59E0B").opacity(0.065)
        case (.emerald, true): return Color(hex: "#10B981").opacity(0.065)
        case (_, true): return Color.white.opacity(0.055)
        case (_, false): return Color.white.opacity(0.88)
        }
    }

    public var cardHoverFill: Color {
        switch (style, isDark) {
        case (.cyber, true): return Color(hex: "#00F0FF").opacity(0.10)
        case (.telemetry, true): return Color(hex: "#1E2129")
        case (.obsidian, true): return Color(hex: "#334155").opacity(0.50)
        case (.solar, true): return Color(hex: "#F59E0B").opacity(0.11)
        case (.emerald, true): return Color(hex: "#10B981").opacity(0.11)
        case (_, true): return Color.white.opacity(0.095)
        case (_, false): return Color.white.opacity(0.98)
        }
    }

    public var border: Color {
        switch (style, isDark) {
        case (.cyber, true): return Color(hex: "#00F0FF").opacity(0.24)
        case (.cyber, false): return Color(hex: "#0891B2").opacity(0.20)
        case (.telemetry, true): return Color.white.opacity(0.085)
        case (.solar, true): return Color(hex: "#F59E0B").opacity(0.16)
        case (.emerald, true): return Color(hex: "#2DD4BF").opacity(0.16)
        case (.mint, false): return Color(hex: "#059669").opacity(0.12)
        case (.sakura, false): return Color(hex: "#DB2777").opacity(0.11)
        case (.seasalt, false): return Color(hex: "#0284C7").opacity(0.12)
        case (.cream, false): return Color(hex: "#92400E").opacity(0.11)
        case (_, true): return Color.white.opacity(0.11)
        case (_, false): return Color(hex: "#0F172A").opacity(0.09)
        }
    }

    public var accent: Color {
        switch (style, isDark) {
        case (.aurora, true): return Color(hex: "#C084FC")
        case (.aurora, false): return Color(hex: "#7C3AED")
        case (.obsidian, true): return Color(hex: "#38BDF8")
        case (.obsidian, false): return Color(hex: "#0284C7")
        case (.cyber, true): return Color(hex: "#00F0FF")
        case (.cyber, false): return Color(hex: "#0891B2")
        case (.telemetry, true): return Color(hex: "#818CF8")
        case (.telemetry, false): return Color(hex: "#4F46E5")
        case (.solar, true): return Color(hex: "#F59E0B")
        case (.solar, false): return Color(hex: "#D97706")
        case (.emerald, true): return Color(hex: "#34D399")
        case (.emerald, false): return Color(hex: "#059669")
        case (.mint, true): return Color(hex: "#34D399")
        case (.mint, false): return Color(hex: "#10B981")
        case (.sakura, true): return Color(hex: "#F472B6")
        case (.sakura, false): return Color(hex: "#EC4899")
        case (.seasalt, true): return Color(hex: "#38BDF8")
        case (.seasalt, false): return Color(hex: "#0EA5E9")
        case (.cream, true): return Color(hex: "#F59E0B")
        case (.cream, false): return Color(hex: "#D97706")
        }
    }

    public var accentSecondary: Color {
        switch (style, isDark) {
        case (.aurora, true): return Color(hex: "#2DD4BF")
        case (.aurora, false): return Color(hex: "#0EA5E9")
        case (.obsidian, true): return Color(hex: "#818CF8")
        case (.obsidian, false): return Color(hex: "#6366F1")
        case (.cyber, true): return Color(hex: "#FF2E97")
        case (.cyber, false): return Color(hex: "#DB2777")
        case (.telemetry, true): return Color(hex: "#22C55E")
        case (.telemetry, false): return Color(hex: "#16A34A")
        case (.solar, true): return Color(hex: "#FB923C")
        case (.solar, false): return Color(hex: "#EA580C")
        case (.emerald, true): return Color(hex: "#2DD4BF")
        case (.emerald, false): return Color(hex: "#0D9488")
        case (.mint, true): return Color(hex: "#38BDF8")
        case (.mint, false): return Color(hex: "#06B6D4")
        case (.sakura, true): return Color(hex: "#FDBA74")
        case (.sakura, false): return Color(hex: "#FB923C")
        case (.seasalt, true): return Color(hex: "#A5B4FC")
        case (.seasalt, false): return Color(hex: "#6366F1")
        case (.cream, true): return Color(hex: "#A3E635")
        case (.cream, false): return Color(hex: "#65A30D")
        }
    }

    public var accentBorder: Color {
        accent.opacity(style == .cyber ? 0.72 : (isDark ? 0.55 : 0.45))
    }

    public var accentSoft: Color {
        accent.opacity(isDark ? 0.18 : 0.12)
    }

    public var primaryText: Color {
        switch (style, isDark) {
        case (.cyber, true): return Color(hex: "#E6FBFF")
        case (.solar, true): return Color(hex: "#FEF3C7")
        case (.emerald, true): return Color(hex: "#ECFDF5")
        case (.cream, false): return Color(hex: "#2C221B")
        case (.sakura, false): return Color(hex: "#331D28")
        case (.mint, false): return Color(hex: "#103025")
        case (.seasalt, false): return Color(hex: "#0F2537")
        case (_, true): return Color(hex: "#F8FAFC")
        case (_, false): return Color(hex: "#0F172A")
        }
    }

    public var secondaryText: Color {
        switch (style, isDark) {
        case (.aurora, true): return Color(hex: "#A5B4FC").opacity(0.88)
        case (.obsidian, true): return Color(hex: "#94A3B8")
        case (.cyber, true): return Color(hex: "#67E8F9").opacity(0.78)
        case (.telemetry, true): return Color(hex: "#A1A1AA")
        case (.solar, true): return Color(hex: "#FCD34D").opacity(0.80)
        case (.emerald, true): return Color(hex: "#6EE7B7").opacity(0.82)
        case (.mint, true): return Color(hex: "#A7F3D0").opacity(0.82)
        case (.sakura, true): return Color(hex: "#FBCFE8").opacity(0.82)
        case (.seasalt, true): return Color(hex: "#BAE6FD").opacity(0.84)
        case (.cream, true): return Color(hex: "#FDE68A").opacity(0.80)
        case (.cream, false): return Color(hex: "#6B5749")
        case (.sakura, false): return Color(hex: "#7A5467")
        case (.mint, false): return Color(hex: "#3C6B5B")
        case (.seasalt, false): return Color(hex: "#3E6380")
        case (_, false): return Color(hex: "#475569")
        }
    }

    public var mutedText: Color {
        isDark ? Color(hex: "#94A3B8").opacity(0.76) : Color(hex: "#64748B").opacity(0.84)
    }

    public var danger: Color {
        switch (style, isDark) {
        case (.cyber, true): return Color(hex: "#FF3366")
        case (_, true): return Color(hex: "#FB7185")
        case (_, false): return Color(hex: "#E11D48")
        }
    }

    public var warning: Color {
        isDark ? Color(hex: "#FACC15") : Color(hex: "#D97706")
    }

    public var success: Color {
        switch (style, isDark) {
        case (.cyber, true): return Color(hex: "#00FF9D")
        case (.telemetry, true): return Color(hex: "#22C55E")
        case (_, true): return Color(hex: "#2DD4BF")
        case (_, false): return Color(hex: "#059669")
        }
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
                ? [accent.opacity(0.24), accentSecondary.opacity(0.16)]
                : [accent.opacity(0.12), accentSecondary.opacity(0.09)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public var glowColors: (topLeft: Color, bottomRight: Color, centerTop: Color) {
        switch style {
        case .aurora:
            return (Color(hex: "#A855F7"), Color(hex: isDark ? "#2DD4BF" : "#0EA5E9"), Color(hex: "#3B82F6"))
        case .obsidian:
            return (Color(hex: "#38BDF8"), Color(hex: "#818CF8"), Color(hex: "#0EA5E9"))
        case .cyber:
            return (Color(hex: "#00F0FF"), Color(hex: "#FF2E97"), Color(hex: "#00FF9D"))
        case .telemetry:
            return (Color(hex: "#6366F1"), Color(hex: "#22C55E"), Color(hex: "#6366F1"))
        case .solar:
            return (Color(hex: "#F59E0B"), Color(hex: "#EA580C"), Color(hex: "#FACC15"))
        case .emerald:
            return (Color(hex: "#10B981"), Color(hex: "#2DD4BF"), Color(hex: "#059669"))
        case .mint:
            return (Color(hex: "#6EE7B7"), Color(hex: "#7DD3FC"), Color(hex: "#A7F3D0"))
        case .sakura:
            return (Color(hex: "#F9A8D4"), Color(hex: "#FDBA74"), Color(hex: "#FBCFE8"))
        case .seasalt:
            return (Color(hex: "#7DD3FC"), Color(hex: "#C7D2FE"), Color(hex: "#BAE6FD"))
        case .cream:
            return (Color(hex: "#FDE68A"), Color(hex: "#BBF7D0"), Color(hex: "#FED7AA"))
        }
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
    @Environment(\.appThemeStyle) private var themeStyle
    @Environment(\.enableAmbientGlow) private var enableAmbientGlow

    public init() {}

    public var body: some View {
        let palette = AuroraPalette(style: themeStyle, colorScheme: colorScheme)
        let glows = palette.glowColors

        ZStack {
            palette.baseBackground

            if enableAmbientGlow {
                if themeStyle.hasGridOverlay {
                    // Subtle Cyber HUD Grid Overlay
                    Canvas { context, size in
                        let step: CGFloat = 24
                        var path = Path()
                        var x: CGFloat = 0
                        while x <= size.width {
                            path.move(to: CGPoint(x: x, y: 0))
                            path.addLine(to: CGPoint(x: x, y: size.height))
                            x += step
                        }
                        var y: CGFloat = 0
                        while y <= size.height {
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: size.width, y: y))
                            y += step
                        }
                        context.stroke(
                            path,
                            with: .color(palette.accent.opacity(palette.isDark ? 0.065 : 0.08)),
                            lineWidth: 0.75
                        )
                    }
                }

                // Top-left Ambient Glow
                RadialGradient(
                    colors: [
                        glows.topLeft.opacity(themeStyle == .telemetry ? (palette.isDark ? 0.10 : 0.06) : (palette.isDark ? 0.22 : 0.13)),
                        Color.clear
                    ],
                    center: UnitPoint(x: 0.12, y: 0.08),
                    startRadius: 20,
                    endRadius: 460
                )

                // Bottom-right Ambient Glow
                RadialGradient(
                    colors: [
                        glows.bottomRight.opacity(themeStyle == .telemetry ? (palette.isDark ? 0.07 : 0.04) : (palette.isDark ? 0.18 : 0.12)),
                        Color.clear
                    ],
                    center: UnitPoint(x: 0.88, y: 0.86),
                    startRadius: 20,
                    endRadius: 480
                )

                // Mid-top Highlight Glow
                RadialGradient(
                    colors: [
                        glows.centerTop.opacity(themeStyle == .telemetry ? 0.05 : (palette.isDark ? 0.12 : 0.08)),
                        Color.clear
                    ],
                    center: UnitPoint(x: 0.56, y: 0.12),
                    startRadius: 10,
                    endRadius: 360
                )
            }
        }
        .ignoresSafeArea()
    }
}

public struct AuroraProgressBar: View {
    let ratio: Double
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appThemeStyle) private var themeStyle

    public var body: some View {
        let palette = AuroraPalette(style: themeStyle, colorScheme: colorScheme)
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
    @Environment(\.appThemeStyle) private var themeStyle
    @State private var isHovered = false

    public init(isChecked: Bool, tint: Color, size: CGFloat = 18, action: @escaping () -> Void) {
        self.isChecked = isChecked
        self.tint = tint
        self.size = size
        self.action = action
    }

    public var body: some View {
        let palette = AuroraPalette(style: themeStyle, colorScheme: colorScheme)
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
