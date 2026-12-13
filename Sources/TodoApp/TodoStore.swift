import Foundation
import Observation
import SwiftUI
import TodoCore

public enum ListDeletePreference: String, CaseIterable, Identifiable, Sendable {
    case ask
    case moveTasksToInbox
    case deleteTasks

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .ask: return "每次删除时询问"
        case .moveTasksToInbox: return "默认保留待办并移回收集箱"
        case .deleteTasks: return "默认连同清单内待办一起删除"
        }
    }
}

@MainActor
@Observable
public final class TodoStore {
    public let repository: TodoRepository

    public var lists: [TodoList] = []
    public var tasks: [TodoTask] = []
    public var selection: NavigationSelection = .smart(.today)
    public var selectedTaskId: UUID?
    public var filterOptions: FilterOptions = FilterOptions()

    public var statusToast: String?
    public var errorMessage: String?

    public var isListEditorPresented: Bool = false
    public var editingList: TodoList?
    public var pendingDeleteList: TodoList?
    public var isSettingsPresented: Bool = false
    public var settingsTab: SettingsTab = .appearance

    public var focusQuickAddToken: Int = 0
    public var focusSearchToken: Int = 0

    private var toastDismissTask: Task<Void, Never>?

    public init(repository: TodoRepository) {
        self.repository = repository
        do {
            try repository.seedDefaultsIfNeeded()
        } catch {
            self.errorMessage = error.localizedDescription
        }
        reload()
        if let first = visibleTasks.first {
            selectedTaskId = first.id
        }
    }

    public static func makeDefault() -> TodoStore {
        do {
            let repo = try TodoRepository(inMemory: false)
            return TodoStore(repository: repo)
        } catch {
            // Fallback to in-memory only if filesystem is unavailable
            let fallback = try! TodoRepository(inMemory: true)
            let store = TodoStore(repository: fallback)
            store.errorMessage = "本地数据库初始化失败，已切换至临时内存模式：\(error.localizedDescription)"
            return store
        }
    }

    public var counts: ViewCounts {
        TaskFilterEngine.computeCounts(tasks: tasks, lists: lists)
    }

    public var visibleTasks: [TodoTask] {
        TaskFilterEngine.filteredTasks(from: tasks, selection: selection, options: filterOptions)
    }

    public var visibleSections: [TaskSection] {
        TaskFilterEngine.sections(for: visibleTasks, selection: selection)
    }

    public var selectedTask: TodoTask? {
        guard let selectedTaskId else { return nil }
        return tasks.first { $0.id == selectedTaskId }
    }

    public var currentViewTitle: String {
        switch selection {
        case .smart(let view):
            return view.title
        case .list(let listId):
            return lists.first(where: { $0.id == listId })?.name ?? "清单"
        }
    }

    public func list(for id: UUID?) -> TodoList? {
        guard let id else { return nil }
        return lists.first { $0.id == id }
    }

    public func reload() {
        do {
            lists = try repository.fetchLists()
            tasks = try repository.fetchTasks()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func showToast(_ message: String) {
        statusToast = message
        toastDismissTask?.cancel()
        toastDismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            self?.statusToast = nil
        }
    }

    // MARK: - Task Actions

    @discardableResult
    public func createTask(
        title: String,
        targetSelection: NavigationSelection? = nil,
        priority: TaskPriority = .none
    ) -> TodoTask? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let context = targetSelection ?? selection
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())

        var listId: UUID? = nil
        var dueDate: Date? = nil

        switch context {
        case .smart(.today):
            dueDate = todayStart
        case .smart(.upcoming):
            dueDate = calendar.date(byAdding: .day, value: 1, to: todayStart)
        case .smart(.inbox), .smart(.all), .smart(.completed):
            break
        case .list(let lid):
            listId = lid
        }

        let newTask = TodoTask(
            listId: listId,
            title: trimmed,
            priority: priority,
            dueDate: dueDate,
            sortOrder: 0,
            createdAt: Date(),
            updatedAt: Date()
        )

        do {
            try repository.upsertTask(newTask)
            reload()
            selectedTaskId = newTask.id
            if selection == .smart(.completed) {
                selection = .smart(.inbox)
            }
            return newTask
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    public func updateTask(_ task: TodoTask) {
        var updated = task
        updated.updatedAt = Date()
        do {
            try repository.upsertTask(updated)
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func toggleTaskCompletion(_ id: UUID) {
        do {
            try repository.toggleTaskCompletion(id: id)
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteTask(_ id: UUID) {
        do {
            try repository.deleteTask(id: id)
            if selectedTaskId == id {
                selectedTaskId = nil
            }
            reload()
            if selectedTaskId == nil {
                selectedTaskId = visibleTasks.first?.id
            }
            showToast("已删除待办")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func rescheduleOverdueToToday() {
        do {
            let count = try repository.rescheduleOverdueToToday()
            reload()
            if count > 0 {
                showToast("已将 \(count) 项逾期待办顺延至今天")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func clearCompletedTasks() {
        do {
            let count = try repository.deleteCompletedTasks()
            if let sel = selectedTaskId, !tasks.contains(where: { $0.id == sel && !$0.isCompleted }) {
                selectedTaskId = nil
            }
            reload()
            showToast("已清理 \(count) 项已完成任务")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Subtask Actions

    public func addSubtask(to taskId: UUID, title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            _ = try repository.addSubtask(taskId: taskId, title: trimmed)
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func toggleSubtask(_ subtaskId: UUID) {
        do {
            try repository.toggleSubtask(id: subtaskId)
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteSubtask(_ subtaskId: UUID) {
        do {
            try repository.deleteSubtask(id: subtaskId)
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - List Actions

    public func openSettings(tab: SettingsTab = .appearance) {
        settingsTab = tab
        isSettingsPresented = true
    }

    public func presentNewListSheet() {
        editingList = nil
        isListEditorPresented = true
    }

    public func presentEditListSheet(_ list: TodoList) {
        editingList = list
        isListEditorPresented = true
    }

    public func saveList(id: UUID?, name: String, icon: String, colorHex: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let list: TodoList
        if let id, var existing = lists.first(where: { $0.id == id }) {
            existing.name = trimmed
            existing.icon = icon
            existing.colorHex = colorHex
            list = existing
        } else {
            let nextOrder = (lists.map(\.sortOrder).max() ?? -1) + 1
            list = TodoList(name: trimmed, icon: icon, colorHex: colorHex, sortOrder: nextOrder)
        }

        do {
            try repository.upsertList(list)
            reload()
            selection = .list(list.id)
            showToast(id == nil ? "已创建清单「\(trimmed)」" : "已更新清单「\(trimmed)」")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func totalTaskCount(inList id: UUID) -> Int {
        tasks.filter { $0.listId == id }.count
    }

    public func requestDeleteList(_ list: TodoList, preference: ListDeletePreference) {
        switch preference {
        case .ask:
            pendingDeleteList = list
        case .moveTasksToInbox:
            deleteList(list.id, strategy: .moveTasksToInbox)
        case .deleteTasks:
            deleteList(list.id, strategy: .deleteTasks)
        }
    }

    public func deleteList(_ id: UUID, strategy: ListDeleteStrategy = .moveTasksToInbox) {
        let name = lists.first(where: { $0.id == id })?.name ?? ""
        do {
            try repository.deleteList(id: id, strategy: strategy)
            if selection == .list(id) {
                selection = .smart(.inbox)
            }
            if let sel = selectedTaskId, strategy == .deleteTasks,
               tasks.first(where: { $0.id == sel })?.listId == id {
                selectedTaskId = nil
            }
            reload()
            if selectedTaskId == nil {
                selectedTaskId = visibleTasks.first?.id
            }
            if strategy == .deleteTasks {
                showToast("已删除清单「\(name)」及其下全部待办")
            } else {
                showToast("已删除清单「\(name)」，其下待办已移回收集箱")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func moveList(_ id: UUID, offset: Int) {
        guard let index = lists.firstIndex(where: { $0.id == id }) else { return }
        let target = index + offset
        guard target >= 0 && target < lists.count else { return }
        var reordered = lists
        let item = reordered.remove(at: index)
        reordered.insert(item, at: target)
        do {
            try repository.reorderLists(orderedIds: reordered.map(\.id))
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Popover Helpers

    public func tasksForPopover(tab: SmartView) -> [TodoTask] {
        TaskFilterEngine.filteredTasks(from: tasks, selection: .smart(tab))
    }

    public func triggerQuickAddFocus() {
        focusQuickAddToken += 1
    }

    public func triggerSearchFocus() {
        focusSearchToken += 1
    }
}
