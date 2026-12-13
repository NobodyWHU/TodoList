import Foundation

public final class TodoRepository: @unchecked Sendable {
    public let database: SQLiteDatabase

    public init(database: SQLiteDatabase) throws {
        self.database = database
        try migrate()
    }

    public convenience init(inMemory: Bool = false) throws {
        let db = try SQLiteDatabase(inMemory: inMemory)
        try self.init(database: db)
    }

    private func migrate() throws {
        try database.execute("""
        CREATE TABLE IF NOT EXISTS schema_migrations (
            version INTEGER PRIMARY KEY,
            applied_at REAL NOT NULL
        );
        """)

        let applied = Set(
            try database.query("SELECT version FROM schema_migrations;").compactMap { $0.int("version") }
        )

        if !applied.contains(1) {
            try database.inTransaction {
                try database.execute("""
                CREATE TABLE IF NOT EXISTS app_meta (
                    key TEXT PRIMARY KEY,
                    value TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS todo_lists (
                    id TEXT PRIMARY KEY,
                    name TEXT NOT NULL,
                    icon TEXT NOT NULL,
                    color_hex TEXT NOT NULL,
                    sort_order INTEGER NOT NULL DEFAULT 0,
                    created_at REAL NOT NULL
                );

                CREATE TABLE IF NOT EXISTS todo_tasks (
                    id TEXT PRIMARY KEY,
                    list_id TEXT REFERENCES todo_lists(id) ON DELETE SET NULL,
                    title TEXT NOT NULL,
                    notes TEXT NOT NULL DEFAULT '',
                    priority INTEGER NOT NULL DEFAULT 0,
                    due_date REAL,
                    is_completed INTEGER NOT NULL DEFAULT 0,
                    completed_at REAL,
                    sort_order INTEGER NOT NULL DEFAULT 0,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL
                );

                CREATE TABLE IF NOT EXISTS subtasks (
                    id TEXT PRIMARY KEY,
                    task_id TEXT NOT NULL REFERENCES todo_tasks(id) ON DELETE CASCADE,
                    title TEXT NOT NULL,
                    is_completed INTEGER NOT NULL DEFAULT 0,
                    sort_order INTEGER NOT NULL DEFAULT 0
                );

                CREATE INDEX IF NOT EXISTS idx_tasks_list_id ON todo_tasks(list_id);
                CREATE INDEX IF NOT EXISTS idx_tasks_due_date ON todo_tasks(due_date);
                CREATE INDEX IF NOT EXISTS idx_tasks_completed ON todo_tasks(is_completed);
                CREATE INDEX IF NOT EXISTS idx_subtasks_task_id ON subtasks(task_id);
                """)

                try database.run(
                    "INSERT INTO schema_migrations (version, applied_at) VALUES (?, ?);",
                    bindings: [.integer(1), .double(Date().timeIntervalSince1970)]
                )
            }
        }
    }

    // MARK: - First-Launch Seeding

    public func seedDefaultsIfNeeded(now: Date = Date(), calendar: Calendar = .current) throws {
        let existing = try database.query(
            "SELECT value FROM app_meta WHERE key = ?;",
            bindings: [.text("seeded_defaults")]
        )
        if !existing.isEmpty { return }

        let listCount = try database.query("SELECT COUNT(*) AS cnt FROM todo_lists;").first?.int("cnt") ?? 0
        let taskCount = try database.query("SELECT COUNT(*) AS cnt FROM todo_tasks;").first?.int("cnt") ?? 0

        try database.inTransaction {
            if listCount == 0 && taskCount == 0 {
                let workList = TodoList(
                    name: "工作研发",
                    icon: "cpu.fill",
                    colorHex: "#A855F7",
                    sortOrder: 0,
                    createdAt: now
                )
                let personalList = TodoList(
                    name: "个人生活",
                    icon: "sparkles",
                    colorHex: "#2DD4BF",
                    sortOrder: 1,
                    createdAt: now
                )
                try upsertList(workList)
                try upsertList(personalList)

                let welcomeId = UUID()
                let welcomeTask = TodoTask(
                    id: welcomeId,
                    listId: workList.id,
                    title: "欢迎使用 TodoList（极光钛金属版）",
                    notes: "所有待办均以 SQLite WAL 模式保存在本地 Application Support 目录。你可以随时在顶部菜单栏快速录入，或在文件菜单导出 Markdown / JSON 备份。",
                    priority: .medium,
                    dueDate: calendar.startOfDay(for: now),
                    sortOrder: 0,
                    createdAt: now,
                    updatedAt: now,
                    subtasks: [
                        Subtask(taskId: welcomeId, title: "体验右上角「深色极光 / 浅色钛银」外观切换", isCompleted: false, sortOrder: 0),
                        Subtask(taskId: welcomeId, title: "点击顶部系统菜单栏图标，试试快捷录入面板", isCompleted: false, sortOrder: 1),
                        Subtask(taskId: welcomeId, title: "在底部清单区创建一个属于自己的自定义清单", isCompleted: false, sortOrder: 2)
                    ]
                )
                try upsertTask(welcomeTask)
            }

            try database.run(
                "INSERT OR REPLACE INTO app_meta (key, value) VALUES (?, ?);",
                bindings: [.text("seeded_defaults"), .text("1")]
            )
        }
    }

    // MARK: - Lists

    public func fetchLists() throws -> [TodoList] {
        let rows = try database.query(
            "SELECT id, name, icon, color_hex, sort_order, created_at FROM todo_lists ORDER BY sort_order ASC, created_at ASC;"
        )
        return rows.compactMap { row in
            guard
                let idStr = row.string("id"),
                let id = UUID(uuidString: idStr),
                let name = row.string("name")
            else { return nil }
            return TodoList(
                id: id,
                name: name,
                icon: row.string("icon") ?? "list.bullet",
                colorHex: row.string("color_hex") ?? "#A855F7",
                sortOrder: row.int("sort_order") ?? 0,
                createdAt: row.date("created_at") ?? Date()
            )
        }
    }

    public func upsertList(_ list: TodoList) throws {
        try database.run(
            """
            INSERT INTO todo_lists (id, name, icon, color_hex, sort_order, created_at)
            VALUES (?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                icon = excluded.icon,
                color_hex = excluded.color_hex,
                sort_order = excluded.sort_order;
            """,
            bindings: [
                .text(list.id.uuidString),
                .text(list.name),
                .text(list.icon),
                .text(list.colorHex),
                .integer(Int64(list.sortOrder)),
                .double(list.createdAt.timeIntervalSince1970)
            ]
        )
    }

    public func deleteList(id: UUID, strategy: ListDeleteStrategy = .moveTasksToInbox) throws {
        try database.inTransaction {
            if strategy == .deleteTasks {
                // Subtasks cascade-delete automatically via foreign key ON DELETE CASCADE
                try database.run(
                    "DELETE FROM todo_tasks WHERE list_id = ?;",
                    bindings: [.text(id.uuidString)]
                )
            }
            // If .moveTasksToInbox, foreign key ON DELETE SET NULL moves tasks back to Inbox safely
            try database.run(
                "DELETE FROM todo_lists WHERE id = ?;",
                bindings: [.text(id.uuidString)]
            )
        }
    }

    public func reorderLists(orderedIds: [UUID]) throws {
        try database.inTransaction {
            for (index, id) in orderedIds.enumerated() {
                try database.run(
                    "UPDATE todo_lists SET sort_order = ? WHERE id = ?;",
                    bindings: [.integer(Int64(index)), .text(id.uuidString)]
                )
            }
        }
    }

    // MARK: - Tasks

    public func fetchTasks() throws -> [TodoTask] {
        let taskRows = try database.query("""
            SELECT id, list_id, title, notes, priority, due_date, is_completed, completed_at, sort_order, created_at, updated_at
            FROM todo_tasks
            ORDER BY sort_order ASC, created_at DESC;
        """)

        let subtaskRows = try database.query("""
            SELECT id, task_id, title, is_completed, sort_order
            FROM subtasks
            ORDER BY sort_order ASC, rowid ASC;
        """)

        var subtasksByTask: [UUID: [Subtask]] = [:]
        for row in subtaskRows {
            guard
                let idStr = row.string("id"),
                let id = UUID(uuidString: idStr),
                let taskIdStr = row.string("task_id"),
                let taskId = UUID(uuidString: taskIdStr),
                let title = row.string("title")
            else { continue }
            let subtask = Subtask(
                id: id,
                taskId: taskId,
                title: title,
                isCompleted: row.bool("is_completed"),
                sortOrder: row.int("sort_order") ?? 0
            )
            subtasksByTask[taskId, default: []].append(subtask)
        }

        return taskRows.compactMap { row in
            guard
                let idStr = row.string("id"),
                let id = UUID(uuidString: idStr),
                let title = row.string("title")
            else { return nil }
            let listId = row.string("list_id").flatMap(UUID.init(uuidString:))
            let priority = TaskPriority(rawValue: row.int("priority") ?? 0) ?? .none
            return TodoTask(
                id: id,
                listId: listId,
                title: title,
                notes: row.string("notes") ?? "",
                priority: priority,
                dueDate: row.date("due_date"),
                isCompleted: row.bool("is_completed"),
                completedAt: row.date("completed_at"),
                sortOrder: row.int("sort_order") ?? 0,
                createdAt: row.date("created_at") ?? Date(),
                updatedAt: row.date("updated_at") ?? Date(),
                subtasks: subtasksByTask[id] ?? []
            )
        }
    }

    public func upsertTask(_ task: TodoTask) throws {
        try database.inTransaction {
            try database.run(
                """
                INSERT INTO todo_tasks (
                    id, list_id, title, notes, priority, due_date,
                    is_completed, completed_at, sort_order, created_at, updated_at
                )
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET
                    list_id = excluded.list_id,
                    title = excluded.title,
                    notes = excluded.notes,
                    priority = excluded.priority,
                    due_date = excluded.due_date,
                    is_completed = excluded.is_completed,
                    completed_at = excluded.completed_at,
                    sort_order = excluded.sort_order,
                    updated_at = excluded.updated_at;
                """,
                bindings: [
                    .text(task.id.uuidString),
                    task.listId.map { .text($0.uuidString) } ?? .null,
                    .text(task.title),
                    .text(task.notes),
                    .integer(Int64(task.priority.rawValue)),
                    task.dueDate.map { .double($0.timeIntervalSince1970) } ?? .null,
                    .integer(task.isCompleted ? 1 : 0),
                    task.completedAt.map { .double($0.timeIntervalSince1970) } ?? .null,
                    .integer(Int64(task.sortOrder)),
                    .double(task.createdAt.timeIntervalSince1970),
                    .double(task.updatedAt.timeIntervalSince1970)
                ]
            )

            // Sync subtasks cleanly for this task
            try database.run(
                "DELETE FROM subtasks WHERE task_id = ?;",
                bindings: [.text(task.id.uuidString)]
            )
            for (index, sub) in task.subtasks.enumerated() {
                try database.run(
                    """
                    INSERT INTO subtasks (id, task_id, title, is_completed, sort_order)
                    VALUES (?, ?, ?, ?, ?);
                    """,
                    bindings: [
                        .text(sub.id.uuidString),
                        .text(task.id.uuidString),
                        .text(sub.title),
                        .integer(sub.isCompleted ? 1 : 0),
                        .integer(Int64(index))
                    ]
                )
            }
        }
    }

    public func deleteTask(id: UUID) throws {
        try database.run(
            "DELETE FROM todo_tasks WHERE id = ?;",
            bindings: [.text(id.uuidString)]
        )
    }

    public func toggleTaskCompletion(id: UUID, now: Date = Date()) throws {
        let rows = try database.query(
            "SELECT is_completed FROM todo_tasks WHERE id = ?;",
            bindings: [.text(id.uuidString)]
        )
        guard let row = rows.first else { return }
        let newCompleted = !row.bool("is_completed")
        try database.run(
            """
            UPDATE todo_tasks
            SET is_completed = ?, completed_at = ?, updated_at = ?
            WHERE id = ?;
            """,
            bindings: [
                .integer(newCompleted ? 1 : 0),
                newCompleted ? .double(now.timeIntervalSince1970) : .null,
                .double(now.timeIntervalSince1970),
                .text(id.uuidString)
            ]
        )
    }

    @discardableResult
    public func rescheduleOverdueToToday(now: Date = Date(), calendar: Calendar = .current) throws -> Int {
        let startOfToday = calendar.startOfDay(for: now).timeIntervalSince1970
        return try database.run(
            """
            UPDATE todo_tasks
            SET due_date = ?, updated_at = ?
            WHERE is_completed = 0 AND due_date IS NOT NULL AND due_date < ?;
            """,
            bindings: [
                .double(startOfToday),
                .double(now.timeIntervalSince1970),
                .double(startOfToday)
            ]
        )
    }

    @discardableResult
    public func deleteCompletedTasks() throws -> Int {
        try database.run("DELETE FROM todo_tasks WHERE is_completed = 1;")
    }

    public func reorderTasks(orderedIds: [UUID]) throws {
        try database.inTransaction {
            for (index, id) in orderedIds.enumerated() {
                try database.run(
                    "UPDATE todo_tasks SET sort_order = ? WHERE id = ?;",
                    bindings: [.integer(Int64(index)), .text(id.uuidString)]
                )
            }
        }
    }

    // MARK: - Subtasks

    public func addSubtask(taskId: UUID, title: String) throws -> Subtask {
        let maxSort = try database.query(
            "SELECT COALESCE(MAX(sort_order), -1) AS m FROM subtasks WHERE task_id = ?;",
            bindings: [.text(taskId.uuidString)]
        ).first?.int("m") ?? -1
        let sub = Subtask(taskId: taskId, title: title, isCompleted: false, sortOrder: maxSort + 1)
        try database.run(
            """
            INSERT INTO subtasks (id, task_id, title, is_completed, sort_order)
            VALUES (?, ?, ?, ?, ?);
            """,
            bindings: [
                .text(sub.id.uuidString),
                .text(taskId.uuidString),
                .text(sub.title),
                .integer(0),
                .integer(Int64(sub.sortOrder))
            ]
        )
        return sub
    }

    public func toggleSubtask(id: UUID) throws {
        try database.run(
            """
            UPDATE subtasks
            SET is_completed = CASE WHEN is_completed = 0 THEN 1 ELSE 0 END
            WHERE id = ?;
            """,
            bindings: [.text(id.uuidString)]
        )
    }

    public func deleteSubtask(id: UUID) throws {
        try database.run("DELETE FROM subtasks WHERE id = ?;", bindings: [.text(id.uuidString)])
    }

    // MARK: - Bulk Backup Operations

    public func replaceAll(lists: [TodoList], tasks: [TodoTask]) throws {
        try database.inTransaction {
            try database.execute("DELETE FROM subtasks;")
            try database.execute("DELETE FROM todo_tasks;")
            try database.execute("DELETE FROM todo_lists;")

            let validListIds = Set(lists.map(\.id))
            for list in lists {
                try upsertList(list)
            }
            for var task in tasks {
                if let lid = task.listId, !validListIds.contains(lid) {
                    task.listId = nil
                }
                try upsertTask(task)
            }
            try database.run(
                "INSERT OR REPLACE INTO app_meta (key, value) VALUES (?, ?);",
                bindings: [.text("seeded_defaults"), .text("1")]
            )
        }
    }

    public func mergeImport(lists: [TodoList], tasks: [TodoTask]) throws {
        try database.inTransaction {
            let existingListIds = Set(try fetchLists().map(\.id))
            let incomingListIds = Set(lists.map(\.id))
            let validListIds = existingListIds.union(incomingListIds)

            for list in lists {
                try upsertList(list)
            }
            for var task in tasks {
                if let lid = task.listId, !validListIds.contains(lid) {
                    task.listId = nil
                }
                try upsertTask(task)
            }
        }
    }
}
