import Foundation

public enum QuickEntryShortcutPreset: String, CaseIterable, Identifiable, Codable, Sendable, Hashable {
    case optionSpace
    case controlOptionSpace
    case optionT
    case controlShiftT
    case commandShiftSpace

    public var id: String { rawValue }

    public var displayLabel: String {
        switch self {
        case .optionSpace: return "⌥ Space"
        case .controlOptionSpace: return "⌃⌥ Space"
        case .optionT: return "⌥ T"
        case .controlShiftT: return "⌃⇧ T"
        case .commandShiftSpace: return "⌘⇧ Space"
        }
    }

    public var descriptionText: String {
        switch self {
        case .optionSpace: return "Option + 空格（默认推荐）"
        case .controlOptionSpace: return "Control + Option + 空格"
        case .optionT: return "Option + T"
        case .controlShiftT: return "Control + Shift + T"
        case .commandShiftSpace: return "Command + Shift + 空格"
        }
    }

    /// Carbon virtual key code (kVK_Space = 49, kVK_ANSI_T = 17)
    public var carbonKeyCode: UInt32 {
        switch self {
        case .optionSpace, .controlOptionSpace, .commandShiftSpace:
            return 49
        case .optionT, .controlShiftT:
            return 17
        }
    }

    /// Carbon modifier flags (cmdKey=256, shiftKey=512, optionKey=2048, controlKey=4096)
    public var carbonModifiers: UInt32 {
        switch self {
        case .optionSpace:
            return 2048 // optionKey
        case .controlOptionSpace:
            return 4096 | 2048 // controlKey | optionKey
        case .optionT:
            return 2048 // optionKey
        case .controlShiftT:
            return 4096 | 512 // controlKey | shiftKey
        case .commandShiftSpace:
            return 256 | 512 // cmdKey | shiftKey
        }
    }
}

public enum QuickEntryDefaultTarget: String, CaseIterable, Identifiable, Codable, Sendable, Hashable {
    case today
    case inbox

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .today: return "今天"
        case .inbox: return "收集箱"
        }
    }
}

public struct QuickEntryConfig: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var preset: QuickEntryShortcutPreset
    public var defaultTarget: QuickEntryDefaultTarget
    public var closeAfterSave: Bool

    public init(
        isEnabled: Bool = true,
        preset: QuickEntryShortcutPreset = .optionSpace,
        defaultTarget: QuickEntryDefaultTarget = .today,
        closeAfterSave: Bool = true
    ) {
        self.isEnabled = isEnabled
        self.preset = preset
        self.defaultTarget = defaultTarget
        self.closeAfterSave = closeAfterSave
    }

    public static let `default` = QuickEntryConfig()
}
