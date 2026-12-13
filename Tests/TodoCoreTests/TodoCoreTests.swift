import Foundation
import Testing
@testable import TodoCore

@Suite("TodoCore Repository, Filter & Backup Tests")
struct TodoCoreTests {
    private var fixedCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        return cal
    }

    private func makeDate(year: Int, month: Int, day: Int, hour: Int = 10) -> Date {
        let comps = DateComponents(year: year, month: month, day: day, hour: hour)
        return fixedCalendar.date(from: comps)!
    }

    @Test("List deletion moves tasks back to Inbox and task deletion cascades subtasks")
    func foreignKeyBehavior() throws {
        let repo = try TodoRepository(inMemory: true)
        let list = TodoList(name: "核心项目", icon: "cpu.fill", colorHex: "#A855F7")
        try repo.upsertList(list)

        let taskId = UUID()
        let task = TodoTask(
            id: taskId,
            listId: list.id,
            title: "完成架构评审",
            priority: .high,
            subtasks: [
                Subtask(taskId: taskId, title: "子任务 1"),
                Subtask(taskId: taskId, title: "子任务 2")
            ]
        )
        try repo.upsertTask(task)

        // Delete list -> task stays alive with listId == nil
        try repo.deleteList(id: list.id)
        let afterListDelete = try repo.fetchTasks()
        #expect(afterListDelete.count == 1)
        #expect(afterListDelete[0].listId == nil)
        #expect(afterListDelete[0].subtasks.count == 2)

        // Delete task -> subtasks cascade deleted
        try repo.deleteTask(id: taskId)
        let remainingTasks = try repo.fetchTasks()
        let remainingSubRows = try repo.database.query("SELECT COUNT(*) AS cnt FROM subtasks;")
        #expect(remainingTasks.isEmpty)
        #expect(remainingSubRows.first?.int("cnt") == 0)
    }

    @Test("GTD Smart Views, Overdue Rescheduling, Search & Counts")
    func filterAndCounts() throws {
        let repo = try TodoRepository(inMemory: true)
        let cal = fixedCalendar
        let now = makeDate(year: 2026, month: 12, day: 12, hour: 15)
        let yesterday = makeDate(year: 2026, month: 12, day: 11, hour: 0)
        let today = makeDate(year: 2026, month: 12, day: 12, hour: 0)
        let tomorrow = makeDate(year: 2026, month: 12, day: 13, hour: 0)
        let nextWeek = makeDate(year: 2026, month: 12, day: 22, hour: 0)

        let work = TodoList(name: "工作")
        try repo.upsertList(work)

        let inboxTask = TodoTask(title: "收集箱想法", notes: "买新显示器")
        let overdueTask = TodoTask(listId: work.id, title: "逾期报告", priority: .high, dueDate: yesterday)
        let todayTaskId = UUID()
        let todayTask = TodoTask(
            id: todayTaskId,
            listId: work.id,
            title: "今日评审",
            priority: .medium,
            dueDate: today,
            subtasks: [Subtask(taskId: todayTaskId, title: "准备极光演示稿")]
        )
        let tomorrowTask = TodoTask(listId: work.id, title: "明日例会", dueDate: tomorrow)
        let laterTask = TodoTask(listId: work.id, title: "月底复盘", dueDate: nextWeek)
        let doneToday = TodoTask(
            listId: work.id,
            title: "已完成备份",
            dueDate: today,
            isCompleted: true,
            completedAt: now
        )

        for t in [inboxTask, overdueTask, todayTask, tomorrowTask, laterTask, doneToday] {
            try repo.upsertTask(t)
        }

        let allTasks = try repo.fetchTasks()
        let lists = try repo.fetchLists()

        let counts = TaskFilterEngine.computeCounts(tasks: allTasks, lists: lists, now: now, calendar: cal)
        #expect(counts.count(for: .inbox) == 1)
        #expect(counts.count(for: .today) == 2) // overdue + today
        #expect(counts.overdueCount == 1)
        #expect(counts.count(for: .upcoming) == 2) // tomorrow + nextWeek
        #expect(counts.count(for: .all) == 5)
        #expect(counts.count(for: .completed) == 1)
        #expect(counts.todayProgress.completed == 1)
        #expect(counts.todayProgress.total == 3)

        // Subtask full-text search
        let searchHits = TaskFilterEngine.filteredTasks(
            from: allTasks,
            selection: .smart(.all),
            options: FilterOptions(searchText: "极光演示稿"),
            now: now,
            calendar: cal
        )
        #expect(searchHits.count == 1)
        #expect(searchHits[0].id == todayTaskId)

        // Upcoming sections grouping
        let upcoming = TaskFilterEngine.filteredTasks(from: allTasks, selection: .smart(.upcoming), now: now, calendar: cal)
        let sections = TaskFilterEngine.sections(for: upcoming, selection: .smart(.upcoming), now: now, calendar: cal)
        #expect(sections.map(\.id) == ["tomorrow", "later"])

        // Reschedule overdue to today
        let moved = try repo.rescheduleOverdueToToday(now: now, calendar: cal)
        #expect(moved == 1)
        let refreshed = try repo.fetchTasks()
        let refreshedCounts = TaskFilterEngine.computeCounts(tasks: refreshed, lists: lists, now: now, calendar: cal)
        #expect(refreshedCounts.overdueCount == 0)
        #expect(refreshedCounts.count(for: .today) == 2)
    }

    @Test("Markdown export and JSON backup/restore round-trip (merge & replace)")
    func backupRoundTrip() throws {
        let repoA = try TodoRepository(inMemory: true)
        let cal = fixedCalendar
        let now = makeDate(year: 2026, month: 12, day: 12, hour: 20)

        let list = TodoList(name: "研发清单", icon: "terminal.fill", colorHex: "#2DD4BF")
        try repoA.upsertList(list)

        let tid = UUID()
        let t1 = TodoTask(
            id: tid,
            listId: list.id,
            title: "打包 TodoList.app",
            notes: "需要执行 codesign 签名",
            priority: .high,
            dueDate: now,
            subtasks: [
                Subtask(taskId: tid, title: "生成 AppIcon.icns", isCompleted: true),
                Subtask(taskId: tid, title: "安装到 Applications", isCompleted: false)
            ]
        )
        let t2 = TodoTask(title: "未分类想法")
        try repoA.upsertTask(t1)
        try repoA.upsertTask(t2)

        let listsA = try repoA.fetchLists()
        let tasksA = try repoA.fetchTasks()

        // Verify Markdown format
        let md = BackupService.exportMarkdown(lists: listsA, tasks: tasksA, generatedAt: now, calendar: cal)
        #expect(md.contains("# TodoList 待办导出"))
        #expect(md.contains("## 收集箱"))
        #expect(md.contains("## 研发清单"))
        #expect(md.contains("- [ ] 打包 TodoList.app `[高] · 截止 2026-12-12`"))
        #expect(md.contains("  - [x] 生成 AppIcon.icns"))
        #expect(md.contains("  - [ ] 安装到 Applications"))

        // Export JSON and restore into a brand new repo
        let jsonData = try BackupService.exportJSON(lists: listsA, tasks: tasksA, exportedAt: now)
        let repoB = try TodoRepository(inMemory: true)
        let existingLocal = TodoTask(title: "本地原有待办")
        try repoB.upsertTask(existingLocal)

        // Merge keeps existing local task + adds imported ones
        let mergeSummary = try BackupService.restore(from: jsonData, mode: .merge, into: repoB)
        #expect(mergeSummary.listCount == 1)
        #expect(mergeSummary.taskCount == 2)
        #expect(try repoB.fetchTasks().count == 3)

        // Replace leaves only backup contents
        _ = try BackupService.restore(from: jsonData, mode: .replace, into: repoB)
        let replacedTasks = try repoB.fetchTasks()
        #expect(replacedTasks.count == 2)
        let restoredMain = replacedTasks.first { $0.id == tid }
        #expect(restoredMain?.subtasks.count == 2)
        #expect(restoredMain?.notes == "需要执行 codesign 签名")
    }

    @Test("File-backed SQLite WAL database persists across reopen")
    func filePersistenceAcrossReopen() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("TodoListTest-\(UUID().uuidString)")
        let dbPath = tmpDir.appendingPathComponent("test.sqlite").path
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        do {
            let db = try SQLiteDatabase(path: dbPath)
            let repo = try TodoRepository(database: db)
            try repo.upsertTask(TodoTask(title: "跨重启持久化验证", priority: .high))
        }

        // Reopen fresh instance from disk
        let db2 = try SQLiteDatabase(path: dbPath)
        let repo2 = try TodoRepository(database: db2)
        let tasks = try repo2.fetchTasks()
        #expect(tasks.count == 1)
        #expect(tasks[0].title == "跨重启持久化验证")
        #expect(tasks[0].priority == .high)
    }

    @Test("Daily reminder defaults (12:00 & 20:00) and dynamic content generation")
    func reminderScheduleAndContent() {
        var config = ReminderConfig.default
        #expect(config.isMasterEnabled == true)
        #expect(config.noon.formattedTime == "12:00")
        #expect(config.evening.formattedTime == "20:00")
        #expect(config.activeSlots.count == 2)
        #expect(config.summaryText == "12:00 · 20:00")

        let countsWithTasks = ViewCounts(
            smartCounts: [.today: 3, .inbox: 1],
            listCounts: [:],
            overdueCount: 1,
            todayProgress: TodayProgress(completed: 2, total: 5)
        )
        let noonMsg = ReminderContentBuilder.makeContent(for: config.noon, counts: countsWithTasks)
        #expect(noonMsg.title.contains("午间"))
        #expect(noonMsg.body.contains("3 项待办未完成"))
        #expect(noonMsg.body.contains("1 项已逾期"))

        let eveningMsg = ReminderContentBuilder.makeContent(for: config.evening, counts: countsWithTasks)
        #expect(eveningMsg.title.contains("晚间"))
        #expect(eveningMsg.body.contains("2/5"))
        #expect(eveningMsg.body.contains("3 项待收尾"))

        let clearedCounts = ViewCounts(
            smartCounts: [.today: 0, .inbox: 0],
            listCounts: [:],
            overdueCount: 0,
            todayProgress: TodayProgress(completed: 4, total: 4)
        )
        let clearedEvening = ReminderContentBuilder.makeContent(for: config.evening, counts: clearedCounts)
        #expect(clearedEvening.body.contains("全部清零"))

        config.noon.isEnabled = false
        #expect(config.activeSlots.count == 1)
        #expect(config.summaryText == "20:00")

        config.isMasterEnabled = false
        #expect(config.activeSlots.isEmpty)
        #expect(config.summaryText == "已关闭")
    }

    @Test("List reordering and deleteList with deleteTasks strategy cascade subtasks")
    func listReorderAndDeleteStrategy() throws {
        let repo = try TodoRepository(inMemory: true)
        let listA = TodoList(name: "清单 A", sortOrder: 0)
        let listB = TodoList(name: "清单 B", sortOrder: 1)
        let listC = TodoList(name: "清单 C", sortOrder: 2)
        try repo.upsertList(listA)
        try repo.upsertList(listB)
        try repo.upsertList(listC)

        // Reorder C -> A -> B
        try repo.reorderLists(orderedIds: [listC.id, listA.id, listB.id])
        let reordered = try repo.fetchLists()
        #expect(reordered.map(\.id) == [listC.id, listA.id, listB.id])

        // Add task + subtask under listB and delete with .deleteTasks
        let tid = UUID()
        let taskInB = TodoTask(
            id: tid,
            listId: listB.id,
            title: "属于 B 的任务",
            subtasks: [Subtask(taskId: tid, title: "B 的子步骤")]
        )
        let taskInA = TodoTask(listId: listA.id, title: "属于 A 的任务")
        try repo.upsertTask(taskInB)
        try repo.upsertTask(taskInA)

        try repo.deleteList(id: listB.id, strategy: .deleteTasks)
        let remainingTasks = try repo.fetchTasks()
        let subCount = try repo.database.query("SELECT COUNT(*) AS cnt FROM subtasks;").first?.int("cnt") ?? -1
        #expect(remainingTasks.count == 1)
        #expect(remainingTasks[0].listId == listA.id)
        #expect(subCount == 0)
    }

    @Test("QuickEntryConfig defaults to Option+Space and maps Carbon keycodes accurately")
    func quickEntryShortcutPresets() throws {
        let cfg = QuickEntryConfig.default
        #expect(cfg.isEnabled == true)
        #expect(cfg.preset == .optionSpace)
        #expect(cfg.preset.displayLabel == "⌥ Space")
        #expect(cfg.preset.carbonKeyCode == 49)
        #expect(cfg.preset.carbonModifiers == 2048)
        #expect(cfg.defaultTarget == .today)
        #expect(cfg.closeAfterSave == true)

        // Codable round-trip
        let data = try JSONEncoder().encode(cfg)
        let decoded = try JSONDecoder().decode(QuickEntryConfig.self, from: data)
        #expect(decoded == cfg)

        // Ensure all presets have unique display labels and valid non-zero modifiers
        let labels = Set(QuickEntryShortcutPreset.allCases.map(\.displayLabel))
        #expect(labels.count == QuickEntryShortcutPreset.allCases.count)
        for preset in QuickEntryShortcutPreset.allCases {
            #expect(preset.carbonModifiers > 0)
        }
    }

    @Test("Task drag reordering persists manual sortOrder")
    func taskManualReordering() throws {
        let repo = try TodoRepository(inMemory: true)
        let t1 = TodoTask(title: "任务 1", sortOrder: 0)
        let t2 = TodoTask(title: "任务 2", sortOrder: 1)
        let t3 = TodoTask(title: "任务 3", sortOrder: 2)
        for t in [t1, t2, t3] { try repo.upsertTask(t) }

        try repo.reorderTasks(orderedIds: [t3.id, t1.id, t2.id])
        let fetched = try repo.fetchTasks()
        let sorted = TaskFilterEngine.filteredTasks(
            from: fetched,
            selection: .smart(.all),
            options: FilterOptions(sortOrder: .manual)
        )
        #expect(sorted.map(\.id) == [t3.id, t1.id, t2.id])
    }

    @Test("UndoHistory restores deleted list, tasks, and subtasks across undo and redo")
    func undoRedoRestoration() throws {
        let repo = try TodoRepository(inMemory: true)
        var history = UndoHistory(maxSteps: 10)

        let list = TodoList(name: "重要项目")
        try repo.upsertList(list)
        let tid = UUID()
        let task = TodoTask(
            id: tid,
            listId: list.id,
            title: "核心任务",
            subtasks: [Subtask(taskId: tid, title: "子步骤 A")]
        )
        try repo.upsertTask(task)

        // Snapshot before destructive delete
        history.record(actionName: "删除清单", lists: try repo.fetchLists(), tasks: try repo.fetchTasks())
        try repo.deleteList(id: list.id, strategy: .deleteTasks)
        #expect(try repo.fetchLists().isEmpty)
        #expect(try repo.fetchTasks().isEmpty)

        // Undo restores list, task, and subtask
        let prev = history.popUndo(currentLists: try repo.fetchLists(), currentTasks: try repo.fetchTasks())
        #expect(prev != nil)
        try repo.replaceAll(lists: prev!.lists, tasks: prev!.tasks)
        let restoredTasks = try repo.fetchTasks()
        #expect(try repo.fetchLists().count == 1)
        #expect(restoredTasks.count == 1)
        #expect(restoredTasks[0].subtasks.count == 1)
        #expect(history.canRedo == true)

        // Redo reapplies deletion
        let next = history.popRedo(currentLists: try repo.fetchLists(), currentTasks: try repo.fetchTasks())
        #expect(next != nil)
        try repo.replaceAll(lists: next!.lists, tasks: next!.tasks)
        #expect(try repo.fetchLists().isEmpty)
        #expect(try repo.fetchTasks().isEmpty)
    }
}
