import Foundation

public struct BackupPayload: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var exportedAt: Date
    public var lists: [TodoList]
    public var tasks: [TodoTask]

    public init(schemaVersion: Int = 1, exportedAt: Date = Date(), lists: [TodoList], tasks: [TodoTask]) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.lists = lists
        self.tasks = tasks
    }
}

public enum ImportMode: String, Sendable, CaseIterable {
    case merge
    case replace
}

public struct RestoreSummary: Sendable, Equatable {
    public var listCount: Int
    public var taskCount: Int
    public var mode: ImportMode

    public init(listCount: Int, taskCount: Int, mode: ImportMode) {
        self.listCount = listCount
        self.taskCount = taskCount
        self.mode = mode
    }
}

public enum BackupService {
    public static func exportJSON(lists: [TodoList], tasks: [TodoTask], exportedAt: Date = Date()) throws -> Data {
        let payload = BackupPayload(schemaVersion: 1, exportedAt: exportedAt, lists: lists, tasks: tasks)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }

    public static func decodeJSON(_ data: Data) throws -> BackupPayload {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(BackupPayload.self, from: data)
    }

    public static func restore(
        from data: Data,
        mode: ImportMode,
        into repository: TodoRepository
    ) throws -> RestoreSummary {
        let payload = try decodeJSON(data)
        switch mode {
        case .merge:
            try repository.mergeImport(lists: payload.lists, tasks: payload.tasks)
        case .replace:
            try repository.replaceAll(lists: payload.lists, tasks: payload.tasks)
        }
        return RestoreSummary(
            listCount: payload.lists.count,
            taskCount: payload.tasks.count,
            mode: mode
        )
    }

    public static func exportMarkdown(
        lists: [TodoList],
        tasks: [TodoTask],
        generatedAt: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        let headerFormatter = DateFormatter()
        headerFormatter.calendar = calendar
        headerFormatter.locale = Locale(identifier: "zh_CN")
        headerFormatter.dateFormat = "yyyy-MM-dd HH:mm"

        let dayFormatter = DateFormatter()
        dayFormatter.calendar = calendar
        dayFormatter.locale = Locale(identifier: "zh_CN")
        dayFormatter.dateFormat = "yyyy-MM-dd"

        let openCount = tasks.filter { !$0.isCompleted }.count
        let completedCount = tasks.count - openCount

        var lines: [String] = [
            "# TodoList 待办导出",
            "",
            "> 导出时间：\(headerFormatter.string(from: generatedAt)) · 待完成 \(openCount) 项 · 已完成 \(completedCount) 项",
            ""
        ]

        func appendTask(_ task: TodoTask) {
            let box = task.isCompleted ? "[x]" : "[ ]"
            var meta: [String] = []
            if !task.priority.markdownTag.isEmpty {
                meta.append(task.priority.markdownTag)
            }
            if let due = task.dueDate {
                meta.append("截止 \(dayFormatter.string(from: due))")
            }
            let suffix = meta.isEmpty ? "" : " `\(meta.joined(separator: " · "))`"
            lines.append("- \(box) \(task.title)\(suffix)")
            let trimmedNotes = task.notes.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedNotes.isEmpty {
                for noteLine in trimmedNotes.components(separatedBy: .newlines) {
                    lines.append("  > \(noteLine)")
                }
            }
            for sub in task.subtasks {
                let sBox = sub.isCompleted ? "[x]" : "[ ]"
                lines.append("  - \(sBox) \(sub.title)")
            }
        }

        // Inbox (uncompleted without list)
        let inboxTasks = tasks.filter { !$0.isCompleted && $0.listId == nil }
        if !inboxTasks.isEmpty {
            lines.append("## 收集箱")
            lines.append("")
            for task in inboxTasks { appendTask(task) }
            lines.append("")
        }

        // Custom lists (uncompleted)
        for list in lists {
            let listTasks = tasks.filter { !$0.isCompleted && $0.listId == list.id }
            if !listTasks.isEmpty {
                lines.append("## \(list.name)")
                lines.append("")
                for task in listTasks { appendTask(task) }
                lines.append("")
            }
        }

        // Completed archive
        let completedTasks = tasks
            .filter(\.isCompleted)
            .sorted { ($0.completedAt ?? $0.updatedAt) > ($1.completedAt ?? $1.updatedAt) }
        if !completedTasks.isEmpty {
            lines.append("## 已完成")
            lines.append("")
            for task in completedTasks { appendTask(task) }
            lines.append("")
        }

        return lines.joined(separator: "\n")
    }
}
