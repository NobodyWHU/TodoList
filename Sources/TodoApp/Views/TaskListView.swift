import SwiftUI
import TodoCore

public struct TaskListView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appThemeStyle) private var themeStyle
    @Bindable var store: TodoStore

    @State private var quickTitle: String = ""
    @State private var quickPriority: TaskPriority = .none
    @FocusState private var isQuickAddFocused: Bool

    private static let headerDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日 · EEEE"
        return f
    }()

    public var body: some View {
        let palette = AuroraPalette(style: themeStyle, colorScheme: colorScheme)
        let sections = store.visibleSections

        VStack(spacing: 0) {
            // Header Area
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.currentViewTitle)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(palette.primaryText)
                        Text(Self.headerDateFormatter.string(from: Date()))
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(palette.secondaryText)
                    }

                    Spacer()

                    // Filter & Sort Controls
                    HStack(spacing: 8) {
                        if store.selection == .smart(.completed) && store.counts.count(for: .completed) > 0 {
                            Button {
                                store.clearCompletedTasks()
                            } label: {
                                Label("清空已完成", systemImage: "trash")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(palette.danger)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(palette.danger.opacity(0.14), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        Menu {
                            Section("优先级筛选") {
                                Button {
                                    store.filterOptions.priorityFilter = nil
                                } label: {
                                    labelCheck("全部优先级", selected: store.filterOptions.priorityFilter == nil)
                                }
                                ForEach([TaskPriority.high, .medium, .low], id: \.self) { p in
                                    Button {
                                        store.filterOptions.priorityFilter = p
                                    } label: {
                                        labelCheck("\(p.displayName)优先级 (\(p.badgeLabel))", selected: store.filterOptions.priorityFilter == p)
                                    }
                                }
                            }

                            Section("排序方式") {
                                ForEach(TaskSortOrder.allCases) { order in
                                    Button {
                                        store.filterOptions.sortOrder = order
                                    } label: {
                                        labelCheck(order.displayName, selected: store.filterOptions.sortOrder == order)
                                    }
                                }
                            }

                            if case .list = store.selection {
                                Divider()
                                Toggle("显示已完成任务", isOn: $store.filterOptions.showCompletedInLists)
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "line.3.horizontal.decrease.circle")
                                Text(filterBadgeTitle)
                                    .font(.system(size: 12, weight: .medium))
                            }
                            .foregroundStyle(hasActiveFilter ? palette.accent : palette.secondaryText)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(hasActiveFilter ? palette.accentSoft : palette.cardFill, in: Capsule())
                            .overlay(
                                Capsule().strokeBorder(hasActiveFilter ? palette.accentBorder : palette.border, lineWidth: 1)
                            )
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }
                }

                // Quick Capture Bar (hidden only on Completed view)
                if store.selection != .smart(.completed) {
                    HStack(spacing: 10) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(palette.accentGradient)

                        TextField(quickAddPlaceholder, text: $quickTitle)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5))
                            .foregroundStyle(palette.primaryText)
                            .focused($isQuickAddFocused)
                            .onSubmit(submitQuickAdd)

                        // Quick priority cycler
                        Button {
                            cycleQuickPriority()
                        } label: {
                            Text(quickPriority == .none ? "优先级" : quickPriority.badgeLabel)
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(quickPriority == .none ? palette.mutedText : palette.priorityColor(quickPriority.rawValue))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(palette.cardHoverFill, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .help("点击循环切换新建任务优先级")

                        Button(action: submitQuickAdd) {
                            Text("↩")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(palette.accent)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(palette.accentSoft, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(quickTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(isQuickAddFocused ? palette.accentBorder : palette.border, lineWidth: isQuickAddFocused ? 1.3 : 1)
                    )
                    .shadow(color: isQuickAddFocused ? palette.accent.opacity(0.18) : .clear, radius: 10, y: 2)
                }

                // Overdue Banner on Today View
                if store.selection == .smart(.today) && store.counts.overdueCount > 0 {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(palette.danger)
                            .font(.system(size: 12))
                        Text("有 \(store.counts.overdueCount) 项任务已逾期")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.primaryText)
                        Spacer()
                        Button("一键顺延至今天") {
                            store.rescheduleOverdueToToday()
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.accentSecondary)
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(palette.danger.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(palette.danger.opacity(0.35), lineWidth: 1)
                    )
                }
            }
            .padding(16)

            // Scrollable Task List
            if sections.isEmpty {
                emptyStateView(palette: palette)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(sections) { section in
                            VStack(alignment: .leading, spacing: 8) {
                                if !section.title.isEmpty {
                                    HStack(spacing: 6) {
                                        Text(section.title)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(section.isHighlightDanger ? palette.danger : palette.secondaryText)
                                        Text("\(section.tasks.count)")
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(palette.mutedText)
                                    }
                                    .padding(.horizontal, 4)
                                }

                                ForEach(section.tasks) { task in
                                    TaskRowCard(
                                        task: task,
                                        list: store.list(for: task.listId),
                                        isSelected: store.selectedTaskId == task.id,
                                        onSelect: { store.selectedTaskId = task.id },
                                        onToggleComplete: { store.toggleTaskCompletion(task.id) },
                                        onMoveToday: {
                                            _ = store.moveTask(task.id, to: .smart(.today))
                                        },
                                        onDelete: { store.deleteTask(task.id) },
                                        onReorderDrop: { draggedId in
                                            store.reorderTask(draggedId: draggedId, onto: task.id)
                                        }
                                    )
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 20)
                }
            }
        }
        .background(palette.panelSurface)
        .onChange(of: store.focusQuickAddToken) { _, _ in
            isQuickAddFocused = true
        }
    }

    private var hasActiveFilter: Bool {
        store.filterOptions.priorityFilter != nil || store.filterOptions.sortOrder != .smartDefault
    }

    private var filterBadgeTitle: String {
        if let p = store.filterOptions.priorityFilter {
            return "\(p.badgeLabel) · \(store.filterOptions.sortOrder.displayName)"
        }
        return store.filterOptions.sortOrder.displayName
    }

    private var quickAddPlaceholder: String {
        switch store.selection {
        case .smart(.today): return "添加今天的待办事项，按回车提交..."
        case .smart(.upcoming): return "添加明天的待办事项，按回车提交..."
        case .smart(.inbox): return "快速记录想法到收集箱，按回车提交..."
        case .list: return "添加到「\(store.currentViewTitle)」，按回车提交..."
        default: return "输入新的待办事项，按回车提交..."
        }
    }

    private func submitQuickAdd() {
        let created = store.createTask(title: quickTitle, priority: quickPriority)
        if created != nil {
            quickTitle = ""
            quickPriority = .none
        }
    }

    private func cycleQuickPriority() {
        switch quickPriority {
        case .none: quickPriority = .high
        case .high: quickPriority = .medium
        case .medium: quickPriority = .low
        case .low: quickPriority = .none
        }
    }

    @ViewBuilder
    private func labelCheck(_ title: String, selected: Bool) -> some View {
        if selected {
            Label(title, systemImage: "checkmark")
        } else {
            Text(title)
        }
    }

    private func emptyStateView(palette: AuroraPalette) -> some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: store.filterOptions.searchText.isEmpty ? "sparkles" : "magnifyingglass")
                .font(.system(size: 32))
                .foregroundStyle(palette.accentGradient)
                .opacity(0.85)
            Text(store.filterOptions.searchText.isEmpty ? "当前视图一片清净" : "未找到匹配的待办事项")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(palette.primaryText)
            Text(store.filterOptions.searchText.isEmpty ? "按 ⌘N 或在上方输入框直接敲下新想法" : "试试更换搜索关键词或清除优先级筛选")
                .font(.system(size: 12))
                .foregroundStyle(palette.mutedText)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

private struct TaskRowCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appThemeStyle) private var themeStyle
    let task: TodoTask
    let list: TodoList?
    let isSelected: Bool
    let onSelect: () -> Void
    let onToggleComplete: () -> Void
    let onMoveToday: () -> Void
    let onDelete: () -> Void
    let onReorderDrop: (UUID) -> Bool

    @State private var isHovered = false
    @State private var isDropTargeted = false

    private static let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日"
        return f
    }()

    var body: some View {
        let palette = AuroraPalette(style: themeStyle, colorScheme: colorScheme)
        let overdue = task.isOverdue()

        HStack(alignment: .top, spacing: 11) {
            AuroraCheckbox(
                isChecked: task.isCompleted,
                tint: task.priority == .none ? palette.accent : palette.priorityColor(task.priority.rawValue),
                size: 18,
                action: onToggleComplete
            )
            .padding(.top, 2)

            VStack(alignment: .leading, spacing: 6) {
                Text(task.title)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(task.isCompleted ? palette.mutedText : palette.primaryText)
                    .strikethrough(task.isCompleted, color: palette.mutedText)
                    .lineLimit(2)

                if hasMeta {
                    HStack(spacing: 6) {
                        if let dueLabel = formattedDueDate {
                            HStack(spacing: 3) {
                                Image(systemName: overdue ? "clock.badge.exclamationmark" : "calendar")
                                    .font(.system(size: 10))
                                Text(dueLabel)
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                            }
                            .foregroundStyle(overdue ? palette.danger : palette.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                overdue ? palette.danger.opacity(0.15) : palette.accentSoft,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                        }

                        if task.priority != .none {
                            let pColor = palette.priorityColor(task.priority.rawValue)
                            Text(task.priority.badgeLabel)
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(pColor)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .strokeBorder(pColor.opacity(0.7), lineWidth: 1)
                                )
                        }

                        if let subText = task.subtaskProgressText {
                            HStack(spacing: 3) {
                                Image(systemName: "checklist")
                                    .font(.system(size: 10))
                                Text(subText)
                                    .font(.system(size: 11, design: .monospaced))
                                    .monospacedDigit()
                            }
                            .foregroundStyle(palette.secondaryText)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(palette.cardHoverFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }

                        if let list {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(Color(hex: list.colorHex))
                                    .frame(width: 6, height: 6)
                                Text(list.name)
                                    .font(.system(size: 11))
                                    .foregroundStyle(palette.mutedText)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            }

            Spacer(minLength: 0)

            if isHovered {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.mutedText.opacity(0.6))
                    .padding(.top, 3)
                    .help("拖动可调整排序，或拖入左侧任意清单 / 视图")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
                    .fill(palette.accentSoft)
            } else if isSelected {
                RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
                    .fill(palette.activeCardGradient)
            } else {
                RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
                    .fill(isHovered ? palette.cardHoverFill : palette.cardFill)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
                .strokeBorder(
                    isDropTargeted ? palette.accent : (isSelected ? palette.accentBorder : (isHovered ? palette.accentBorder.opacity(0.45) : palette.border)),
                    lineWidth: isDropTargeted ? 1.8 : 1
                )
        )
        .overlay(alignment: .top) {
            if isDropTargeted {
                Capsule()
                    .fill(palette.accentGradient)
                    .frame(height: 2.5)
                    .padding(.horizontal, 10)
                    .offset(y: -2)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
        .onTapGesture(perform: onSelect)
        .onHover { isHovered = $0 }
        .draggable(task.id.uuidString) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle")
                    .foregroundStyle(palette.accent)
                Text(task.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(palette.accent, lineWidth: 1))
        }
        .dropDestination(for: String.self) { items, _ in
            guard let idString = items.first, let draggedId = UUID(uuidString: idString) else {
                return false
            }
            return onReorderDrop(draggedId)
        } isTargeted: { targeted in
            withAnimation(.easeInOut(duration: 0.14)) {
                isDropTargeted = targeted
            }
        }
        .contextMenu {
            Button {
                onToggleComplete()
            } label: {
                Label(task.isCompleted ? "标记为未完成" : "标记为已完成", systemImage: task.isCompleted ? "arrow.uturn.backward" : "checkmark.circle")
            }
            if !task.isCompleted {
                Button {
                    onMoveToday()
                } label: {
                    Label("移至今天", systemImage: "sparkles")
                }
            }
            Divider()
            Button(role: .destructive) {
                onDelete()
            } label: {
                Label("删除待办", systemImage: "trash")
            }
        }
    }

    private var hasMeta: Bool {
        task.dueDate != nil || task.priority != .none || !task.subtasks.isEmpty || list != nil
    }

    private var formattedDueDate: String? {
        guard let due = task.dueDate else { return nil }
        let cal = Calendar.current
        if cal.isDateInToday(due) { return "今天" }
        if cal.isDateInTomorrow(due) { return "明天" }
        if cal.isDateInYesterday(due) { return task.isCompleted ? "昨天" : "已逾期 · 昨天" }
        let text = Self.shortDateFormatter.string(from: due)
        return task.isOverdue() ? "逾期 · \(text)" : text
    }
}
