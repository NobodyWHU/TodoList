import Foundation

public struct ReminderSlot: Codable, Equatable, Hashable, Sendable, Identifiable {
    public var id: String
    public var label: String
    public var hour: Int
    public var minute: Int
    public var isEnabled: Bool

    public init(id: String, label: String, hour: Int, minute: Int, isEnabled: Bool = true) {
        self.id = id
        self.label = label
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
        self.isEnabled = isEnabled
    }

    public var formattedTime: String {
        String(format: "%02d:%02d", hour, minute)
    }

    public var notificationIdentifier: String {
        "todolist.reminder.\(id)"
    }
}

public struct ReminderConfig: Codable, Equatable, Sendable {
    public var isMasterEnabled: Bool
    public var noon: ReminderSlot
    public var evening: ReminderSlot

    public init(
        isMasterEnabled: Bool = true,
        noon: ReminderSlot = ReminderSlot(id: "noon", label: "午间检查", hour: 12, minute: 0, isEnabled: true),
        evening: ReminderSlot = ReminderSlot(id: "evening", label: "晚间复盘", hour: 20, minute: 0, isEnabled: true)
    ) {
        self.isMasterEnabled = isMasterEnabled
        self.noon = noon
        self.evening = evening
    }

    public static let `default` = ReminderConfig()

    public var allSlots: [ReminderSlot] {
        [noon, evening]
    }

    public var activeSlots: [ReminderSlot] {
        guard isMasterEnabled else { return [] }
        return allSlots.filter(\.isEnabled)
    }

    public var summaryText: String {
        let active = activeSlots
        guard !active.isEmpty else { return "已关闭" }
        return active.map(\.formattedTime).joined(separator: " · ")
    }
}

public struct ReminderNotificationContent: Equatable, Sendable {
    public var title: String
    public var body: String

    public init(title: String, body: String) {
        self.title = title
        self.body = body
    }
}

public enum ReminderContentBuilder {
    public static func makeContent(for slot: ReminderSlot, counts: ViewCounts) -> ReminderNotificationContent {
        let todayRemaining = counts.count(for: .today)
        let inboxRemaining = counts.count(for: .inbox)
        let overdue = counts.overdueCount
        let done = counts.todayProgress.completed
        let total = counts.todayProgress.total

        let overdueSuffix = overdue > 0 ? "（含 \(overdue) 项已逾期）" : ""

        if slot.id == "noon" {
            let title = "午间待办检查 · TodoList"
            let body: String
            if todayRemaining > 0 {
                body = "今日还有 \(todayRemaining) 项待办未完成\(overdueSuffix)，花 1 分钟检查一下进度吧！"
            } else if inboxRemaining > 0 {
                body = "今日待办已清空，收集箱还有 \(inboxRemaining) 项想法待整理 ✨"
            } else {
                body = "今日待办已全部清零，顺手确认一下午后的新安排吧 ✨"
            }
            return ReminderNotificationContent(title: title, body: body)
        } else {
            let title = "晚间待办复盘 · TodoList"
            let body: String
            if todayRemaining > 0 {
                body = "今天已完成 \(done)/\(total) 项，还有 \(todayRemaining) 项待收尾\(overdueSuffix)，点击检查 TodoList。"
            } else if done > 0 {
                body = "太棒了！今天已完成 \(done) 项待办且全部清零，顺手规划一下明天吧 🌙"
            } else {
                body = "今日待办全部清空，睡前花 1 分钟查看明天计划吧 🌙"
            }
            return ReminderNotificationContent(title: title, body: body)
        }
    }

    public static func makeTestContent(config: ReminderConfig, counts: ViewCounts) -> ReminderNotificationContent {
        let todayRemaining = counts.count(for: .today)
        return ReminderNotificationContent(
            title: "TodoList 右上角提醒测试",
            body: "每日定时检查已就绪（\(config.summaryText)），当前今日待办剩余 \(todayRemaining) 项。"
        )
    }
}
