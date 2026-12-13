import Foundation

public enum TaskPriority: Int, Codable, CaseIterable, Sendable, Hashable, Comparable {
    case none = 0
    case low = 1
    case medium = 2
    case high = 3

    public static func < (lhs: TaskPriority, rhs: TaskPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var displayName: String {
        switch self {
        case .none: return "普通"
        case .low: return "低"
        case .medium: return "中"
        case .high: return "高"
        }
    }

    public var badgeLabel: String {
        switch self {
        case .none: return ""
        case .low: return "P3"
        case .medium: return "P2"
        case .high: return "P1"
        }
    }

    public var markdownTag: String {
        switch self {
        case .none: return ""
        case .low: return "[低]"
        case .medium: return "[中]"
        case .high: return "[高]"
        }
    }
}

public enum SmartView: String, Codable, CaseIterable, Sendable, Hashable, Identifiable {
    case inbox
    case today
    case upcoming
    case all
    case completed

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .inbox: return "收集箱"
        case .today: return "今天"
        case .upcoming: return "即将到来"
        case .all: return "全部待办"
        case .completed: return "已完成"
        }
    }

    public var systemImage: String {
        switch self {
        case .inbox: return "tray.fill"
        case .today: return "sparkles"
        case .upcoming: return "calendar.badge.clock"
        case .all: return "square.stack.3d.up.fill"
        case .completed: return "checkmark.seal.fill"
        }
    }
}

public enum NavigationSelection: Hashable, Sendable {
    case smart(SmartView)
    case list(UUID)
}

public enum TaskSortOrder: String, Codable, CaseIterable, Sendable, Hashable, Identifiable {
    case smartDefault
    case manual
    case priorityDesc
    case dueDateAsc
    case createdDesc

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .smartDefault: return "智能排序"
        case .manual: return "手动拖拽排序"
        case .priorityDesc: return "按优先级"
        case .dueDateAsc: return "按截止日期"
        case .createdDesc: return "按创建时间"
        }
    }
}

public enum ListDeleteStrategy: String, Codable, CaseIterable, Sendable, Hashable, Identifiable {
    case moveTasksToInbox
    case deleteTasks

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .moveTasksToInbox: return "保留待办并移回收集箱"
        case .deleteTasks: return "连同清单内待办一起删除"
        }
    }
}

public struct TodoList: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var icon: String
    public var colorHex: String
    public var sortOrder: Int
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        icon: String = "list.bullet",
        colorHex: String = "#A855F7",
        sortOrder: Int = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }
}

public struct Subtask: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var taskId: UUID
    public var title: String
    public var isCompleted: Bool
    public var sortOrder: Int

    public init(
        id: UUID = UUID(),
        taskId: UUID,
        title: String,
        isCompleted: Bool = false,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.taskId = taskId
        self.title = title
        self.isCompleted = isCompleted
        self.sortOrder = sortOrder
    }
}

public struct TodoTask: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var listId: UUID?
    public var title: String
    public var notes: String
    public var priority: TaskPriority
    public var dueDate: Date?
    public var isCompleted: Bool
    public var completedAt: Date?
    public var sortOrder: Int
    public var createdAt: Date
    public var updatedAt: Date
    public var subtasks: [Subtask]

    public init(
        id: UUID = UUID(),
        listId: UUID? = nil,
        title: String,
        notes: String = "",
        priority: TaskPriority = .none,
        dueDate: Date? = nil,
        isCompleted: Bool = false,
        completedAt: Date? = nil,
        sortOrder: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        subtasks: [Subtask] = []
    ) {
        self.id = id
        self.listId = listId
        self.title = title
        self.notes = notes
        self.priority = priority
        self.dueDate = dueDate
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.subtasks = subtasks
    }

    public func isOverdue(relativeTo now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard !isCompleted, let dueDate else { return false }
        let startOfToday = calendar.startOfDay(for: now)
        return calendar.startOfDay(for: dueDate) < startOfToday
    }

    public func isDueToday(relativeTo now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let dueDate else { return false }
        return calendar.isDate(dueDate, inSameDayAs: now)
    }

    public func isUpcoming(relativeTo now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard !isCompleted, let dueDate else { return false }
        let startOfToday = calendar.startOfDay(for: now)
        guard let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) else {
            return false
        }
        return calendar.startOfDay(for: dueDate) >= startOfTomorrow
    }

    public var completedSubtaskCount: Int {
        subtasks.filter(\.isCompleted).count
    }

    public var subtaskProgressText: String? {
        guard !subtasks.isEmpty else { return nil }
        return "\(completedSubtaskCount)/\(subtasks.count)"
    }
}
