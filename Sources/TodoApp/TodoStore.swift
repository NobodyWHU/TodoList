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
    public var toastOffersUndo: Bool = false
    public var errorMessage: String?

    public var isListEditorPresented: Bool = false
    public var editingList: TodoList?
    public var pendingDeleteList: TodoList?
    public var isSettingsPresented: Bool = false
    public var settingsTab: SettingsTab = .appearance

    public var focusQuickAddToken: Int = 0
    public var focusSearchToken: Int = 0

    private var undoHistory = UndoHistory(maxSteps: 40)
    public var canUndo: Bool { undoHistory.canUndo }
    public var canRedo: Bool { undoHistory.canRedo }
    public var undoActionTitle: String { undoHistory.nextUndoActionName ?? "撤销" }
    public var redoActionTitle: String { undoHistory.nextRedoActionName ?? "重做" }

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

    public func showToast(_ message: String, allowUndo: Bool = false) {
        statusToast = message
        toastOffersUndo = allowUndo && undoHistory.canUndo
        toastDismissTask?.cancel()
        toastDismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: allowUndo ? 4_200_000_000 : 2_600_000_000)
            guard !Task.isCancelled else { return }
            self?.statusToast = nil
            self?.toastOffersUndo = false
        }
    }

    private func recordUndo(_ actionName: String) {
        undoHistory.record(actionName: actionName, lists: lists, tasks: tasks)
    }

    public func undo() {
        guard let previous = undoHistory.popUndo(currentLists: lists, currentTasks: tasks) else { return }
        do {
            try repository.replaceAll(lists: previous.lists, tasks: previous.tasks)
            reload()
            if case .list(let lid) = selection, !lists.contains(where: { $0.id == lid }) {
                selection = .smart(.inbox)
            }
            if let sel = selectedTaskId, !tasks.contains(where: { $0.id == sel }) {
                selectedTaskId = visibleTasks.first?.id
            }
            showToast("已撤销：\(previous.actionName)")
        } catch {
            errorMessage = "撤销失败：\(error.localizedDescription)"
        }
    }

    public func redo() {
        guard let next = undoHistory.popRedo(currentLists: lists, currentTasks: tasks) else { return }
        do {
            try repository.replaceAll(lists: next.lists, tasks: next.tasks)
            reload()
            if case .list(let lid) = selection, !lists.contains(where: { $0.id == lid }) {
                selection = .smart(.inbox)
            }
            if let sel = selectedTaskId, !tasks.contains(where: { $0.id == sel }) {
                selectedTaskId = visibleTasks.first?.id
            }
            showToast("已重做：\(next.actionName)")
        } catch {
            errorMessage = "重做失败：\(error.localizedDescription)"
        }
    }

    // MARK: - Task Actions

    @discardableResult
    public func createTask(
        title: String,
        notes: String = "",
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

        let nextTopOrder = (tasks.map(\.sortOrder).min() ?? 0) - 1
        let newTask = TodoTask(
            listId: listId,
            title: trimmed,
            notes: notes,
            priority: priority,
            dueDate: dueDate,
            sortOrder: nextTopOrder,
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
        let title = tasks.first(where: { $0.id == id })?.title ?? "待办"
        let wasCompleted = tasks.first(where: { $0.id == id })?.isCompleted ?? false
        recordUndo(wasCompleted ? "恢复待办" : "完成待办")
        do {
            try repository.toggleTaskCompletion(id: id)
            reload()
            if !wasCompleted {
                showToast("已完成「\(title)」", allowUndo: true)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteTask(_ id: UUID) {
        let title = tasks.first(where: { $0.id == id })?.title ?? "待办"
        recordUndo("删除待办「\(title)」")
        do {
            try repository.deleteTask(id: id)
            if selectedTaskId == id {
                selectedTaskId = nil
            }
            reload()
            if selectedTaskId == nil {
                selectedTaskId = visibleTasks.first?.id
            }
            showToast("已删除待办「\(title)」", allowUndo: true)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func rescheduleOverdueToToday() {
        recordUndo("顺延逾期待办")
        do {
            let count = try repository.rescheduleOverdueToToday()
            reload()
            if count > 0 {
                showToast("已将 \(count) 项逾期待办顺延至今天", allowUndo: true)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func clearCompletedTasks() {
        recordUndo("清空已完成待办")
        do {
            let count = try repository.deleteCompletedTasks()
            if let sel = selectedTaskId, !tasks.contains(where: { $0.id == sel && !$0.isCompleted }) {
                selectedTaskId = nil
            }
            reload()
            showToast("已清理 \(count) 项已完成任务", allowUndo: true)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Drag & Drop Reorder / Move

    @discardableResult
    public func reorderTask(draggedId: UUID, onto targetId: UUID) -> Bool {
        guard draggedId != targetId else { return false }
        var visibleIds = visibleTasks.map(\.id)
        guard let fromIndex = visibleIds.firstIndex(of: draggedId),
              let toIndex = visibleIds.firstIndex(of: targetId) else {
            return false
        }

        recordUndo("拖拽调整排序")

        let moved = visibleIds.remove(at: fromIndex)
        visibleIds.insert(moved, at: toIndex)

        let visibleSet = Set(visibleIds)
        let otherIds = tasks.map(\.id).filter { !visibleSet.contains($0) }
        let fullOrder = visibleIds + otherIds

        let switchedToManual = (filterOptions.sortOrder != .manual)
        if switchedToManual {
            filterOptions.sortOrder = .manual
        }

        do {
            try repository.reorderTasks(orderedIds: fullOrder)
            reload()
            showToast(switchedToManual ? "已调整顺序（已自动切换为手动拖拽排序）" : "已调整待办顺序", allowUndo: true)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    @discardableResult
    public func moveTask(_ taskId: UUID, to destination: NavigationSelection) -> Bool {
        guard var task = tasks.first(where: { $0.id == taskId }) else { return false }
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let message: String

        switch destination {
        case .list(let listId):
            guard let targetList = lists.first(where: { $0.id == listId }) else { return false }
            if task.listId == listId && !task.isCompleted { return false }
            recordUndo("移动待办至「\(targetList.name)」")
            task.listId = listId
            if task.isCompleted {
                task.isCompleted = false
                task.completedAt = nil
            }
            message = "已将「\(task.title)」移至「\(targetList.name)」"

        case .smart(.inbox):
            if task.listId == nil && !task.isCompleted { return false }
            recordUndo("移回收集箱")
            task.listId = nil
            task.isCompleted = false
            task.completedAt = nil
            message = "已将「\(task.title)」移回收集箱"

        case .smart(.today):
            recordUndo("安排至今天")
            task.dueDate = todayStart
            task.isCompleted = false
            task.completedAt = nil
            message = "已将「\(task.title)」安排至今天"

        case .smart(.upcoming):
            recordUndo("安排至明天")
            task.dueDate = cal.date(byAdding: .day, value: 1, to: todayStart)
            task.isCompleted = false
            task.completedAt = nil
            message = "已将「\(task.title)」安排至明天"

        case .smart(.completed):
            if task.isCompleted { return false }
            recordUndo("完成待办")
            task.isCompleted = true
            task.completedAt = Date()
            message = "已完成「\(task.title)」"

        case .smart(.all):
            if !task.isCompleted { return false }
            recordUndo("恢复待办")
            task.isCompleted = false
            task.completedAt = nil
            message = "已恢复「\(task.title)」"
        }

        task.updatedAt = Date()
        do {
            try repository.upsertTask(task)
            reload()
            showToast(message, allowUndo: true)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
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
        recordUndo("删除子任务")
        do {
            try repository.deleteSubtask(id: subtaskId)
            reload()
            showToast("已删除子任务", allowUndo: true)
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
        recordUndo("删除清单「\(name)」")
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
                showToast("已删除清单「\(name)」及其下全部待办", allowUndo: true)
            } else {
                showToast("已删除清单「\(name)」，其下待办已移回收集箱", allowUndo: true)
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
