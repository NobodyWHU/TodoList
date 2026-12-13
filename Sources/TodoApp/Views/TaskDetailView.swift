import SwiftUI
import TodoCore

public struct TaskDetailView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appThemeStyle) private var themeStyle
    let store: TodoStore

    @State private var draftTitle: String = ""
    @State private var draftNotes: String = ""
    @State private var newSubtaskTitle: String = ""
    @State private var loadedTaskId: UUID?

    private static let timestampFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    public var body: some View {
        let palette = AuroraPalette(style: themeStyle, colorScheme: colorScheme)

        Group {
            if let task = store.selectedTask {
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            // Top Inspector Header
                            HStack {
                                Text("TASK INSPECTOR")
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(palette.mutedText)
                                Spacer()
                                Button {
                                    store.toggleTaskCompletion(task.id)
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                                        Text(task.isCompleted ? "已完成" : "标记完成")
                                    }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(task.isCompleted ? palette.success : palette.accent)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(
                                        task.isCompleted ? palette.success.opacity(0.16) : palette.accentSoft,
                                        in: Capsule()
                                    )
                                }
                                .buttonStyle(.plain)
                            }

                            // Editable Title
                            TextField("待办标题", text: $draftTitle, axis: .vertical)
                                .textFieldStyle(.plain)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(palette.primaryText)
                                .lineLimit(1...4)
                                .onChange(of: draftTitle) { _, newValue in
                                    guard loadedTaskId == task.id else { return }
                                    let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                                    guard !trimmed.isEmpty, trimmed != task.title else { return }
                                    var updated = task
                                    updated.title = trimmed
                                    store.updateTask(updated)
                                }

                            // List & Priority Controls
                            VStack(alignment: .leading, spacing: 12) {
                                // List Picker
                                HStack {
                                    Label("所属清单", systemImage: "folder")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(palette.secondaryText)
                                    Spacer()
                                    Picker("", selection: Binding(
                                        get: { task.listId },
                                        set: { newListId in
                                            var updated = task
                                            updated.listId = newListId
                                            store.updateTask(updated)
                                        }
                                    )) {
                                        Text("收集箱").tag(UUID?.none)
                                        ForEach(store.lists) { list in
                                            Text(list.name).tag(UUID?.some(list.id))
                                        }
                                    }
                                    .labelsHidden()
                                    .pickerStyle(.menu)
                                    .frame(maxWidth: 160)
                                }

                                Divider().overlay(palette.border)

                                // Priority Segmented Pills
                                VStack(alignment: .leading, spacing: 6) {
                                    Label("优先级", systemImage: "flag")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(palette.secondaryText)

                                    HStack(spacing: 6) {
                                        ForEach(TaskPriority.allCases, id: \.self) { p in
                                            let isCurrent = task.priority == p
                                            let tint = p == .none ? palette.accent : palette.priorityColor(p.rawValue)
                                            Button {
                                                var updated = task
                                                updated.priority = p
                                                store.updateTask(updated)
                                            } label: {
                                                Text(p.displayName)
                                                    .font(.system(size: 12, weight: isCurrent ? .semibold : .regular))
                                                    .foregroundStyle(isCurrent ? tint : palette.secondaryText)
                                                    .frame(maxWidth: .infinity)
                                                    .padding(.vertical, 6)
                                                    .background(
                                                        isCurrent ? tint.opacity(0.18) : palette.cardFill,
                                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                    )
                                                    .overlay(
                                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                            .strokeBorder(isCurrent ? tint.opacity(0.65) : palette.border, lineWidth: 1)
                                                    )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }

                                Divider().overlay(palette.border)

                                // Due Date Controls
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Label("截止日期", systemImage: "calendar")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(palette.secondaryText)
                                        Spacer()
                                        if task.dueDate != nil {
                                            Button("清除") {
                                                var updated = task
                                                updated.dueDate = nil
                                                store.updateTask(updated)
                                            }
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(palette.mutedText)
                                            .buttonStyle(.plain)
                                        }
                                    }

                                    HStack(spacing: 6) {
                                        quickDatePill("今天", daysOffset: 0, task: task, palette: palette)
                                        quickDatePill("明天", daysOffset: 1, task: task, palette: palette)
                                        quickDatePill("3天后", daysOffset: 3, task: task, palette: palette)
                                        quickDatePill("下周", daysOffset: 7, task: task, palette: palette)
                                    }

                                    HStack {
                                        Text("自定义日期")
                                            .font(.system(size: 12))
                                            .foregroundStyle(palette.mutedText)
                                        Spacer()
                                        DatePicker(
                                            "",
                                            selection: Binding(
                                                get: { task.dueDate ?? Date() },
                                                set: { newDate in
                                                    var updated = task
                                                    updated.dueDate = Calendar.current.startOfDay(for: newDate)
                                                    store.updateTask(updated)
                                                }
                                            ),
                                            displayedComponents: .date
                                        )
                                        .labelsHidden()
                                        .datePickerStyle(.compact)
                                    }
                                }
                            }
                            .padding(12)
                            .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(palette.border, lineWidth: 1)
                            )

                            // Subtasks Section
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Label("子任务拆解", systemImage: "checklist")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(palette.secondaryText)
                                    Spacer()
                                    Text("\(task.completedSubtaskCount)/\(task.subtasks.count)")
                                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                        .monospacedDigit()
                                        .foregroundStyle(palette.accent)
                                }

                                VStack(spacing: 6) {
                                    ForEach(task.subtasks) { sub in
                                        HStack(spacing: 8) {
                                            AuroraCheckbox(
                                                isChecked: sub.isCompleted,
                                                tint: palette.accentSecondary,
                                                size: 15
                                            ) {
                                                store.toggleSubtask(sub.id)
                                            }
                                            Text(sub.title)
                                                .font(.system(size: 12.5))
                                                .foregroundStyle(sub.isCompleted ? palette.mutedText : palette.primaryText)
                                                .strikethrough(sub.isCompleted)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                            Button {
                                                store.deleteSubtask(sub.id)
                                            } label: {
                                                Image(systemName: "xmark")
                                                    .font(.system(size: 10, weight: .semibold))
                                                    .foregroundStyle(palette.mutedText)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 7)
                                        .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .strokeBorder(palette.border, lineWidth: 1)
                                        )
                                    }

                                    // Inline add subtask
                                    HStack(spacing: 8) {
                                        Image(systemName: "plus")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(palette.accent)
                                        TextField("添加子步骤，回车确认...", text: $newSubtaskTitle)
                                            .textFieldStyle(.plain)
                                            .font(.system(size: 12.5))
                                            .foregroundStyle(palette.primaryText)
                                            .onSubmit {
                                                submitSubtask(for: task.id)
                                            }
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(palette.cardFill.opacity(0.6), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .strokeBorder(palette.border, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                                    )
                                }
                            }

                            // Notes Section
                            VStack(alignment: .leading, spacing: 6) {
                                Label("备注", systemImage: "note.text")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.secondaryText)

                                TextEditor(text: $draftNotes)
                                    .font(.system(size: 13))
                                    .foregroundStyle(palette.primaryText)
                                    .scrollContentBackground(.hidden)
                                    .frame(minHeight: 110)
                                    .padding(8)
                                    .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(palette.border, lineWidth: 1)
                                    )
                                    .onChange(of: draftNotes) { _, newValue in
                                        guard loadedTaskId == task.id, newValue != task.notes else { return }
                                        var updated = task
                                        updated.notes = newValue
                                        store.updateTask(updated)
                                    }
                            }
                        }
                        .padding(16)
                    }

                    Divider().overlay(palette.border)

                    // Footer Metadata & Delete
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("创建于 \(Self.timestampFormatter.string(from: task.createdAt))")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(palette.mutedText)
                            if let completedAt = task.completedAt {
                                Text("完成于 \(Self.timestampFormatter.string(from: completedAt))")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(palette.success)
                            }
                        }
                        Spacer()
                        Button(role: .destructive) {
                            store.deleteTask(task.id)
                        } label: {
                            Label("删除", systemImage: "trash")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.danger)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(palette.danger.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut(.delete, modifiers: .command)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
                .onAppear { syncDraft(from: task) }
                .onChange(of: task.id) { _, _ in syncDraft(from: task) }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "sidebar.right")
                        .font(.system(size: 28))
                        .foregroundStyle(palette.accentGradient)
                        .opacity(0.75)
                    Text("选择一条待办以查看或编辑详情")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.mutedText)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(palette.detailSurface)
    }

    private func syncDraft(from task: TodoTask) {
        loadedTaskId = nil
        draftTitle = task.title
        draftNotes = task.notes
        newSubtaskTitle = ""
        loadedTaskId = task.id
    }

    private func submitSubtask(for taskId: UUID) {
        let trimmed = newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.addSubtask(to: taskId, title: trimmed)
        newSubtaskTitle = ""
    }

    private func quickDatePill(_ label: String, daysOffset: Int, task: TodoTask, palette: AuroraPalette) -> some View {
        let cal = Calendar.current
        let targetDate = cal.date(byAdding: .day, value: daysOffset, to: cal.startOfDay(for: Date()))!
        let isSame = task.dueDate.map { cal.isDate($0, inSameDayAs: targetDate) } ?? false

        return Button {
            var updated = task
            updated.dueDate = targetDate
            store.updateTask(updated)
        } label: {
            Text(label)
                .font(.system(size: 11.5, weight: isSame ? .semibold : .regular))
                .foregroundStyle(isSame ? palette.accent : palette.secondaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(
                    isSame ? palette.accentSoft : palette.cardFill,
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(isSame ? palette.accentBorder : palette.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}
