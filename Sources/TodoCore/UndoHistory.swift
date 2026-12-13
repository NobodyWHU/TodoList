import Foundation

public struct TodoSnapshot: Equatable, Sendable {
    public var actionName: String
    public var lists: [TodoList]
    public var tasks: [TodoTask]

    public init(actionName: String, lists: [TodoList], tasks: [TodoTask]) {
        self.actionName = actionName
        self.lists = lists
        self.tasks = tasks
    }
}

public struct UndoHistory: Sendable {
    public let maxSteps: Int
    private var undoStack: [TodoSnapshot] = []
    private var redoStack: [TodoSnapshot] = []

    public init(maxSteps: Int = 40) {
        self.maxSteps = max(1, maxSteps)
    }

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }
    public var nextUndoActionName: String? { undoStack.last?.actionName }
    public var nextRedoActionName: String? { redoStack.last?.actionName }

    public mutating func record(actionName: String, lists: [TodoList], tasks: [TodoTask]) {
        undoStack.append(TodoSnapshot(actionName: actionName, lists: lists, tasks: tasks))
        if undoStack.count > maxSteps {
            undoStack.removeFirst(undoStack.count - maxSteps)
        }
        redoStack.removeAll()
    }

    public mutating func popUndo(currentLists: [TodoList], currentTasks: [TodoTask]) -> TodoSnapshot? {
        guard let previous = undoStack.popLast() else { return nil }
        redoStack.append(TodoSnapshot(actionName: previous.actionName, lists: currentLists, tasks: currentTasks))
        return previous
    }

    public mutating func popRedo(currentLists: [TodoList], currentTasks: [TodoTask]) -> TodoSnapshot? {
        guard let next = redoStack.popLast() else { return nil }
        undoStack.append(TodoSnapshot(actionName: next.actionName, lists: currentLists, tasks: currentTasks))
        return next
    }

    public mutating func clear() {
        undoStack.removeAll()
        redoStack.removeAll()
    }
}
