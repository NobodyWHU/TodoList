import AppKit
import SwiftUI
import TodoCore

public struct MenuBarPopoverView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appThemeStyle) private var themeStyle
    @Environment(\.openWindow) private var openWindow

    let store: TodoStore
    let notificationManager: NotificationManager
    @Binding var appearanceMode: AppearanceMode

    @State private var activeTab: SmartView = .today
    @State private var quickText: String = ""

    public var body: some View {
        let palette = AuroraPalette(style: themeStyle, colorScheme: colorScheme)
        let items = store.tasksForPopover(tab: activeTab)
        let counts = store.counts

        ZStack {
            AuroraBackgroundView()

            VStack(spacing: 12) {
                // Header
                HStack {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(palette.accent)
                            .frame(width: 8, height: 8)
                            .shadow(color: palette.accent, radius: 5)
                        Text("快捷待办")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(palette.primaryText)
                    }

                    Spacer()

                    HStack(spacing: 4) {
                        tabButton(.today, label: "今天 (\(counts.count(for: .today)))", palette: palette)
                        tabButton(.inbox, label: "收集箱 (\(counts.count(for: .inbox)))", palette: palette)
                    }
                    .padding(3)
                    .background(palette.cardFill, in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
                }

                // Quick Capture
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(palette.accentGradient)
                    TextField(activeTab == .today ? "随时记一条今天的待办..." : "随时丢入收集箱...", text: $quickText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .foregroundStyle(palette.primaryText)
                        .onSubmit(submitQuick)
                    Button(action: submitQuick) {
                        Text("↩")
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(palette.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(palette.accentSoft, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(quickText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(palette.accentBorder.opacity(0.6), lineWidth: 1))

                // Task List
                if items.isEmpty {
                    VStack(spacing: 6) {
                        Spacer()
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 26))
                            .foregroundStyle(palette.accentGradient)
                        Text(activeTab == .today ? "今日待办已全部清零" : "收集箱空空如也")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.primaryText)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, minHeight: 220)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 7) {
                            ForEach(items) { task in
                                HStack(spacing: 9) {
                                    AuroraCheckbox(
                                        isChecked: task.isCompleted,
                                        tint: task.priority == .none ? palette.accent : palette.priorityColor(task.priority.rawValue),
                                        size: 16
                                    ) {
                                        store.toggleTaskCompletion(task.id)
                                    }

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(task.title)
                                            .font(.system(size: 12.5, weight: .medium))
                                            .foregroundStyle(palette.primaryText)
                                            .lineLimit(1)
                                        if let subText = task.subtaskProgressText {
                                            Text("子任务 \(subText)")
                                                .font(.system(size: 10.5, design: .monospaced))
                                                .foregroundStyle(palette.mutedText)
                                        }
                                    }

                                    Spacer(minLength: 4)

                                    if task.isOverdue() {
                                        Text("逾期")
                                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(palette.danger)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 2)
                                            .background(palette.danger.opacity(0.15), in: Capsule())
                                    } else if task.priority != .none {
                                        Text(task.priority.badgeLabel)
                                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                            .foregroundStyle(palette.priorityColor(task.priority.rawValue))
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(palette.border, lineWidth: 1)
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .onTapGesture {
                                    store.selection = .smart(activeTab)
                                    store.selectedTaskId = task.id
                                    openMainWindow()
                                }
                            }
                        }
                    }
                    .frame(minHeight: 220, maxHeight: 260)
                }

                // Today Progress Strip
                VStack(spacing: 5) {
                    HStack {
                        Text("今日进度")
                            .font(.system(size: 11))
                            .foregroundStyle(palette.mutedText)
                        Spacer()
                        Text("\(counts.todayProgress.percentage)% (\(counts.todayProgress.completed)/\(counts.todayProgress.total))")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(palette.accent)
                    }
                    AuroraProgressBar(ratio: counts.todayProgress.ratio)
                }

                Divider().overlay(palette.border)

                // Footer Actions
                HStack {
                    Button {
                        openMainWindow()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "macwindow")
                            Text("打开主工作台")
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.accent)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button {
                        store.openSettings(tab: .appearance)
                        openMainWindow()
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .help("打开设置与主题切换")

                    Button {
                        store.openSettings(tab: .reminders)
                        openMainWindow()
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: notificationManager.config.isMasterEnabled ? "bell.badge.fill" : "bell.slash")
                                .font(.system(size: 11))
                            Text(notificationManager.config.isMasterEnabled ? notificationManager.config.summaryText : "提醒")
                                .font(.system(size: 10.5, design: .monospaced))
                        }
                        .foregroundStyle(notificationManager.config.isMasterEnabled ? palette.accentSecondary : palette.mutedText)
                    }
                    .buttonStyle(.plain)
                    .help("每日定时提醒设置")

                    Button {
                        appearanceMode = (appearanceMode == .dark) ? .light : .dark
                    } label: {
                        Image(systemName: appearanceMode == .dark ? "sun.max.fill" : "moon.stars.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .help("切换深色极光 / 浅色钛银")

                    Button("导出") {
                        BackupFileManager.exportMarkdown(store: store)
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(palette.secondaryText)
                    .buttonStyle(.plain)

                    Button("退出") {
                        NSApp.terminate(nil)
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(palette.mutedText)
                    .buttonStyle(.plain)
                }
            }
            .padding(14)
        }
        .frame(width: 356)
    }

    private func tabButton(_ tab: SmartView, label: String, palette: AuroraPalette) -> some View {
        let active = activeTab == tab
        return Button {
            activeTab = tab
        } label: {
            Text(label)
                .font(.system(size: 11, weight: active ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(active ? palette.accent : palette.mutedText)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(active ? palette.accentSoft : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func submitQuick() {
        let created = store.createTask(title: quickText, targetSelection: .smart(activeTab))
        if created != nil {
            quickText = ""
        }
    }

    private func openMainWindow() {
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }
}
