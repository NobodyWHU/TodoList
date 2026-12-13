import Foundation

public struct FilterOptions: Equatable, Sendable {
    public var searchText: String
    public var priorityFilter: TaskPriority?
    public var sortOrder: TaskSortOrder
    public var showCompletedInLists: Bool

    public init(
        searchText: String = "",
        priorityFilter: TaskPriority? = nil,
        sortOrder: TaskSortOrder = .smartDefault,
        showCompletedInLists: Bool = false
    ) {
        self.searchText = searchText
        self.priorityFilter = priorityFilter
        self.sortOrder = sortOrder
        self.showCompletedInLists = showCompletedInLists
    }
}

public struct TaskSection: Identifiable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var isHighlightDanger: Bool
    public var tasks: [TodoTask]

    public init(id: String, title: String, isHighlightDanger: Bool = false, tasks: [TodoTask]) {
        self.id = id
        self.title = title
        self.isHighlightDanger = isHighlightDanger
        self.tasks = tasks
    }
}

public struct TodayProgress: Equatable, Sendable {
    public var completed: Int
    public var total: Int

    public var ratio: Double {
        guard total > 0 else { return 0 }
        return Double(completed) / Double(total)
    }

    public var percentage: Int {
        Int((ratio * 100).rounded())
    }
}

public struct ViewCounts: Equatable, Sendable {
    public var smartCounts: [SmartView: Int]
    public var listCounts: [UUID: Int]
    public var overdueCount: Int
    public var todayProgress: TodayProgress

    public func count(for view: SmartView) -> Int {
        smartCounts[view] ?? 0
    }

    public func count(for listId: UUID) -> Int {
        listCounts[listId] ?? 0
    }
}

public enum TaskFilterEngine {
    public static func filteredTasks(
        from tasks: [TodoTask],
        selection: NavigationSelection,
        options: FilterOptions = FilterOptions(),
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [TodoTask] {
        var result = tasks.filter { task in
            switch selection {
            case .smart(.inbox):
                return !task.isCompleted && task.listId == nil
            case .smart(.today):
                return !task.isCompleted && (task.isDueToday(relativeTo: now, calendar: calendar) || task.isOverdue(relativeTo: now, calendar: calendar))
            case .smart(.upcoming):
                return task.isUpcoming(relativeTo: now, calendar: calendar)
            case .smart(.all):
                return !task.isCompleted
            case .smart(.completed):
                return task.isCompleted
            case .list(let listId):
                let matchesList = task.listId == listId
                return options.showCompletedInLists ? matchesList : (matchesList && !task.isCompleted)
            }
        }

        if let priorityFilter = options.priorityFilter {
            result = result.filter { $0.priority == priorityFilter }
        }

        let trimmed = options.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            result = result.filter { task in
                task.title.localizedCaseInsensitiveContains(trimmed)
                    || task.notes.localizedCaseInsensitiveContains(trimmed)
                    || task.subtasks.contains { $0.title.localizedCaseInsensitiveContains(trimmed) }
            }
        }

        return sort(result, selection: selection, order: options.sortOrder)
    }

    public static func sort(
        _ tasks: [TodoTask],
        selection: NavigationSelection,
        order: TaskSortOrder
    ) -> [TodoTask] {
        tasks.sorted { lhs, rhs in
            if selection == .smart(.completed) {
                let lDate = lhs.completedAt ?? lhs.updatedAt
                let rDate = rhs.completedAt ?? rhs.updatedAt
                return lDate > rDate
            }

            if lhs.isCompleted != rhs.isCompleted {
                return !lhs.isCompleted
            }

            switch order {
            case .manual:
                if lhs.sortOrder != rhs.sortOrder {
                    return lhs.sortOrder < rhs.sortOrder
                }
                return lhs.createdAt > rhs.createdAt

            case .smartDefault:
                if lhs.dueDate != rhs.dueDate {
                    switch (lhs.dueDate, rhs.dueDate) {
                    case let (l?, r?):
                        if l != r { return l < r }
                    case (_?, nil):
                        return true
                    case (nil, _?):
                        return false
                    case (nil, nil):
                        break
                    }
                }
                if lhs.priority != rhs.priority {
                    return lhs.priority > rhs.priority
                }
                if lhs.sortOrder != rhs.sortOrder {
                    return lhs.sortOrder < rhs.sortOrder
                }
                return lhs.createdAt > rhs.createdAt

            case .priorityDesc:
                if lhs.priority != rhs.priority {
                    return lhs.priority > rhs.priority
                }
                return lhs.createdAt > rhs.createdAt

            case .dueDateAsc:
                switch (lhs.dueDate, rhs.dueDate) {
                case let (l?, r?):
                    if l != r { return l < r }
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                case (nil, nil):
                    break
                }
                return lhs.priority > rhs.priority

            case .createdDesc:
                return lhs.createdAt > rhs.createdAt
            }
        }
    }

    public static func sections(
        for tasks: [TodoTask],
        selection: NavigationSelection,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [TaskSection] {
        switch selection {
        case .smart(.today):
            let overdue = tasks.filter { $0.isOverdue(relativeTo: now, calendar: calendar) }
            let dueToday = tasks.filter { !$0.isOverdue(relativeTo: now, calendar: calendar) }
            var sections: [TaskSection] = []
            if !overdue.isEmpty {
                sections.append(TaskSection(id: "overdue", title: "已逾期", isHighlightDanger: true, tasks: overdue))
            }
            if !dueToday.isEmpty {
                sections.append(TaskSection(id: "today", title: "今日待办", isHighlightDanger: false, tasks: dueToday))
            }
            return sections

        case .smart(.upcoming):
            let startOfToday = calendar.startOfDay(for: now)
            let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? startOfToday
            let startOfDayAfterTomorrow = calendar.date(byAdding: .day, value: 2, to: startOfToday) ?? startOfToday
            let endOfNext7Days = calendar.date(byAdding: .day, value: 7, to: startOfToday) ?? startOfToday

            var tomorrow: [TodoTask] = []
            var thisWeek: [TodoTask] = []
            var later: [TodoTask] = []

            for task in tasks {
                guard let due = task.dueDate else { continue }
                let day = calendar.startOfDay(for: due)
                if day >= startOfTomorrow && day < startOfDayAfterTomorrow {
                    tomorrow.append(task)
                } else if day >= startOfDayAfterTomorrow && day <= endOfNext7Days {
                    thisWeek.append(task)
                } else {
                    later.append(task)
                }
            }

            var result: [TaskSection] = []
            if !tomorrow.isEmpty { result.append(TaskSection(id: "tomorrow", title: "明天", tasks: tomorrow)) }
            if !thisWeek.isEmpty { result.append(TaskSection(id: "week", title: "未来 7 天", tasks: thisWeek)) }
            if !later.isEmpty { result.append(TaskSection(id: "later", title: "后续计划", tasks: later)) }
            return result

        default:
            guard !tasks.isEmpty else { return [] }
            return [TaskSection(id: "default", title: "", tasks: tasks)]
        }
    }

    public static func computeCounts(
        tasks: [TodoTask],
        lists: [TodoList],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> ViewCounts {
        var smartCounts: [SmartView: Int] = [:]
        var listCounts: [UUID: Int] = [:]
        for list in lists { listCounts[list.id] = 0 }

        var inbox = 0
        var today = 0
        var upcoming = 0
        var allOpen = 0
        var completed = 0
        var overdue = 0
        var todayCompleted = 0

        for task in tasks {
            if task.isCompleted {
                completed += 1
                let completedToday = task.completedAt.map { calendar.isDate($0, inSameDayAs: now) } ?? false
                let dueToday = task.isDueToday(relativeTo: now, calendar: calendar)
                if completedToday || dueToday {
                    todayCompleted += 1
                }
            } else {
                allOpen += 1
                if task.listId == nil {
                    inbox += 1
                } else if let lid = task.listId {
                    listCounts[lid, default: 0] += 1
                }
                let isOver = task.isOverdue(relativeTo: now, calendar: calendar)
                if isOver { overdue += 1 }
                if isOver || task.isDueToday(relativeTo: now, calendar: calendar) {
                    today += 1
                } else if task.isUpcoming(relativeTo: now, calendar: calendar) {
                    upcoming += 1
                }
            }
        }

        smartCounts[.inbox] = inbox
        smartCounts[.today] = today
        smartCounts[.upcoming] = upcoming
        smartCounts[.all] = allOpen
        smartCounts[.completed] = completed

        let progress = TodayProgress(completed: todayCompleted, total: today + todayCompleted)
        return ViewCounts(
            smartCounts: smartCounts,
            listCounts: listCounts,
            overdueCount: overdue,
            todayProgress: progress
        )
    }
}
