import SwiftUI
import TodoCore

public struct SidebarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appThemeStyle) private var themeStyle
    @AppStorage("listDeletePreference") private var listDeletePrefRaw: String = ListDeletePreference.ask.rawValue
    let store: TodoStore

    private var deletePreference: ListDeletePreference {
        ListDeletePreference(rawValue: listDeletePrefRaw) ?? .ask
    }

    public var body: some View {
        let palette = AuroraPalette(style: themeStyle, colorScheme: colorScheme)
        let counts = store.counts

        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Smart Views
                    VStack(alignment: .leading, spacing: 4) {
                        sectionHeader("智能视图", palette: palette)
                        ForEach(SmartView.allCases) { view in
                            SidebarNavRow(
                                title: view.title,
                                icon: view.systemImage,
                                iconColor: smartViewColor(view, palette: palette),
                                count: counts.count(for: view),
                                isSelected: store.selection == .smart(view),
                                isAlertBadge: view == .today && counts.overdueCount > 0,
                                onTaskDrop: { taskId in
                                    store.moveTask(taskId, to: .smart(view))
                                }
                            ) {
                                store.selection = .smart(view)
                                syncSelection()
                            }
                        }
                    }

                    // Custom Lists
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            sectionHeader("我的清单", palette: palette)
                            Spacer()
                            Button {
                                store.openSettings(tab: .lists)
                            } label: {
                                Image(systemName: "slider.horizontal.3")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(palette.mutedText)
                            }
                            .buttonStyle(.plain)
                            .help("管理清单（排序 / 增删 / 配置删除策略）")

                            Button {
                                store.presentNewListSheet()
                            } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(palette.accent)
                            }
                            .buttonStyle(.plain)
                            .help("新建清单 (⇧⌘N)")
                            .padding(.trailing, 6)
                        }

                        if store.lists.isEmpty {
                            Text("点击右上角 + 创建第一个清单")
                                .font(.system(size: 12))
                                .foregroundStyle(palette.mutedText)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                        } else {
                            ForEach(store.lists) { list in
                                SidebarNavRow(
                                    title: list.name,
                                    icon: list.icon,
                                    iconColor: Color(hex: list.colorHex),
                                    count: counts.count(for: list.id),
                                    isSelected: store.selection == .list(list.id),
                                    isAlertBadge: false,
                                    onEdit: { store.presentEditListSheet(list) },
                                    onDelete: { store.requestDeleteList(list, preference: deletePreference) },
                                    onTaskDrop: { taskId in
                                        store.moveTask(taskId, to: .list(list.id))
                                    }
                                ) {
                                    store.selection = .list(list.id)
                                    syncSelection()
                                }
                                .contextMenu {
                                    Button {
                                        store.presentEditListSheet(list)
                                    } label: {
                                        Label("编辑清单", systemImage: "pencil")
                                    }
                                    Button {
                                        store.openSettings(tab: .lists)
                                    } label: {
                                        Label("管理清单顺序...", systemImage: "arrow.up.arrow.down")
                                    }
                                    Divider()
                                    Button(role: .destructive) {
                                        store.requestDeleteList(list, preference: deletePreference)
                                    } label: {
                                        Label("删除清单...", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(12)
            }

            Divider()
                .overlay(palette.border)

            // Bottom Today Progress Card
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    HStack(spacing: 5) {
                        Image(systemName: "bolt.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.accentSecondary)
                        Text("今日推进")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.secondaryText)
                    }
                    Spacer()
                    Text("\(counts.todayProgress.percentage)% (\(counts.todayProgress.completed)/\(counts.todayProgress.total))")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(palette.accent)
                }

                AuroraProgressBar(ratio: counts.todayProgress.ratio)

                HStack {
                    Button {
                        store.presentNewListSheet()
                    } label: {
                        Label("新建清单", systemImage: "plus")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.secondaryText)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Text("SQLite WAL")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(palette.mutedText)
                }
                .padding(.top, 2)
            }
            .padding(12)
            .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: 1)
            )
            .padding(12)
        }
        .background(palette.sidebarSurface)
    }

    private func sectionHeader(_ title: String, palette: AuroraPalette) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(palette.mutedText)
            .textCase(.uppercase)
            .padding(.horizontal, 10)
            .padding(.bottom, 2)
    }

    private func smartViewColor(_ view: SmartView, palette: AuroraPalette) -> Color {
        switch view {
        case .inbox: return Color(hex: "#38BDF8")
        case .today: return palette.accent
        case .upcoming: return palette.accentSecondary
        case .all: return Color(hex: "#818CF8")
        case .completed: return palette.success
        }
    }

    private func syncSelection() {
        let visible = store.visibleTasks
        if let sel = store.selectedTaskId, visible.contains(where: { $0.id == sel }) {
            return
        }
        store.selectedTaskId = visible.first?.id
    }
}

private struct SidebarNavRow: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appThemeStyle) private var themeStyle
    let title: String
    let icon: String
    let iconColor: Color
    let count: Int
    let isSelected: Bool
    let isAlertBadge: Bool
    var onEdit: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil
    var onTaskDrop: ((UUID) -> Bool)? = nil
    let action: () -> Void

    @State private var isHovered = false
    @State private var isDropTargeted = false

    var body: some View {
        let palette = AuroraPalette(style: themeStyle, colorScheme: colorScheme)
        HStack(spacing: 6) {
            Button(action: action) {
                HStack(spacing: 9) {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isSelected ? palette.accent : iconColor)
                        .frame(width: 18)

                    Text(title)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? palette.primaryText : palette.primaryText.opacity(0.86))
                        .lineLimit(1)

                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isHovered, (onEdit != nil || onDelete != nil) {
                HStack(spacing: 4) {
                    if let onEdit {
                        Button(action: onEdit) {
                            Image(systemName: "pencil")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(palette.secondaryText)
                                .frame(width: 20, height: 20)
                                .background(palette.cardFill, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .help("编辑清单")
                    }
                    if let onDelete {
                        Button(action: onDelete) {
                            Image(systemName: "trash")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(palette.danger)
                                .frame(width: 20, height: 20)
                                .background(palette.danger.opacity(0.14), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .help("删除清单")
                    }
                }
                .transition(.opacity)
            } else if count > 0 {
                Text("\(count)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(isAlertBadge ? palette.danger : (isSelected ? palette.accent : palette.mutedText))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        isAlertBadge ? palette.danger.opacity(0.16) : (isSelected ? palette.accentSoft : Color.clear),
                        in: Capsule()
                    )
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(palette.accentSoft)
            } else if isSelected {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(palette.activeCardGradient)
            } else if isHovered {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(palette.cardHoverFill)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(
                    isDropTargeted ? palette.accent : (isSelected ? palette.accentBorder : Color.clear),
                    lineWidth: isDropTargeted ? 1.6 : 1
                )
        )
        .scaleEffect(isDropTargeted ? 1.02 : 1.0)
        .animation(.easeOut(duration: 0.14), value: isDropTargeted)
        .onHover { isHovered = $0 }
        .dropDestination(for: String.self) { items, _ in
            guard let onTaskDrop,
                  let idString = items.first,
                  let taskId = UUID(uuidString: idString) else {
                return false
            }
            return onTaskDrop(taskId)
        } isTargeted: { targeted in
            isDropTargeted = targeted
        }
    }
}
