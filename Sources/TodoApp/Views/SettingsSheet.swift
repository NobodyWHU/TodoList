import AppKit
import SwiftUI
import TodoCore
import UserNotifications

public enum SettingsTab: String, CaseIterable, Identifiable {
    case appearance
    case lists
    case quickEntry
    case reminders
    case storage

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .appearance: return "外观主题"
        case .lists: return "清单管理"
        case .quickEntry: return "全局速记"
        case .reminders: return "定时提醒"
        case .storage: return "数据备份"
        }
    }

    public var icon: String {
        switch self {
        case .appearance: return "paintbrush.fill"
        case .lists: return "list.bullet.rectangle.portrait.fill"
        case .quickEntry: return "bolt.fill"
        case .reminders: return "bell.badge.fill"
        case .storage: return "externaldrive.fill"
        }
    }
}

public struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appThemeStyle) private var currentTheme

    let store: TodoStore
    @Bindable var notificationManager: NotificationManager
    @Bindable var hotKeyManager: GlobalHotKeyManager

    @Binding var selectedTab: SettingsTab
    @Binding var themeStyle: AppThemeStyle
    @Binding var appearanceMode: AppearanceMode
    @Binding var enableAmbientGlow: Bool
    @Binding var compactMenuBarIcon: Bool

    @AppStorage("listDeletePreference") private var listDeletePrefRaw: String = ListDeletePreference.ask.rawValue
    @State private var isSendingTest = false
    @State private var isLocalListEditorPresented = false
    @State private var localEditingList: TodoList?
    @State private var localPendingDeleteList: TodoList?

    private var deletePreferenceBinding: Binding<ListDeletePreference> {
        Binding(
            get: { ListDeletePreference(rawValue: listDeletePrefRaw) ?? .ask },
            set: { listDeletePrefRaw = $0.rawValue }
        )
    }

    public var body: some View {
        let palette = AuroraPalette(style: currentTheme, colorScheme: colorScheme)

        ZStack {
            AuroraBackgroundView()

            VStack(spacing: 0) {
                // Header + Segmented Tabs
                HStack(spacing: 12) {
                    HStack(spacing: 9) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(palette.accentGradient)
                                .frame(width: 30, height: 30)
                                .shadow(color: palette.accent.opacity(0.4), radius: 7)
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text("TodoList 设置")
                                .font(.system(size: 15.5, weight: .bold))
                                .foregroundStyle(palette.primaryText)
                            Text("主题风格实时切换 · 自动保存")
                                .font(.system(size: 11))
                                .foregroundStyle(palette.mutedText)
                        }
                    }

                    Spacer()

                    // Tab Bar
                    HStack(spacing: 4) {
                        ForEach(SettingsTab.allCases) { tab in
                            let active = selectedTab == tab
                            Button {
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    selectedTab = tab
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: tab.icon)
                                        .font(.system(size: 11.5))
                                    Text(tab.title)
                                        .font(.system(size: 12, weight: active ? .semibold : .medium))
                                }
                                .foregroundStyle(active ? palette.accent : palette.secondaryText)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(active ? palette.accentSoft : Color.clear, in: Capsule())
                                .overlay(
                                    Capsule().strokeBorder(active ? palette.accentBorder : Color.clear, lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(palette.cardFill, in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)

                Divider().overlay(palette.border)

                // Tab Body
                ScrollView {
                    Group {
                        switch selectedTab {
                        case .appearance:
                            appearanceTab(palette: palette)
                        case .lists:
                            listsTab(palette: palette)
                        case .quickEntry:
                            quickEntryTab(palette: palette)
                        case .reminders:
                            remindersTab(palette: palette)
                        case .storage:
                            storageTab(palette: palette)
                        }
                    }
                    .padding(20)
                }

                Divider().overlay(palette.border)

                // Footer
                HStack {
                    if selectedTab == .reminders {
                        Button {
                            isSendingTest = true
                            notificationManager.lastError = nil
                            Task {
                                let ok = await notificationManager.sendTestNotification(counts: store.counts)
                                isSendingTest = false
                                if ok {
                                    store.showToast("已触发测试通知，1 秒后将在屏幕右上角弹出")
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "paperplane.fill")
                                Text(isSendingTest ? "发送中..." : "立即发送测试提醒")
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(palette.accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(palette.accentSoft, in: Capsule())
                            .overlay(Capsule().strokeBorder(palette.accentBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .disabled(isSendingTest)
                    } else if selectedTab == .quickEntry {
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                QuickEntryPanelController.shared.show()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "bolt.fill")
                                Text("立即呼出悬浮速记预览")
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(palette.accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(palette.accentSoft, in: Capsule())
                            .overlay(Capsule().strokeBorder(palette.accentBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text("当前风格：\(themeStyle.name)（\(appearanceMode.label)）")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(palette.mutedText)
                    }

                    Spacer()

                    Button("完成") {
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.accent)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
        }
        .frame(width: 740, height: 590)
        .sheet(isPresented: $isLocalListEditorPresented) {
            ListEditorSheet(store: store, existingList: localEditingList) { toDelete in
                handleListDelete(toDelete)
            }
            .preferredColorScheme(appearanceMode.preferredColorScheme)
            .environment(\.appThemeStyle, themeStyle)
            .environment(\.enableAmbientGlow, enableAmbientGlow)
        }
        .confirmationDialog(
            "删除清单「\(localPendingDeleteList?.name ?? "")」",
            isPresented: Binding(
                get: { localPendingDeleteList != nil },
                set: { if !$0 { localPendingDeleteList = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let target = localPendingDeleteList {
                let count = store.totalTaskCount(inList: target.id)
                Button(count > 0 ? "仅删除清单（将 \(count) 项待办移回收集箱）" : "确认删除清单") {
                    store.deleteList(target.id, strategy: .moveTasksToInbox)
                    localPendingDeleteList = nil
                }
                if count > 0 {
                    Button("连同清单内 \(count) 项待办一起删除", role: .destructive) {
                        store.deleteList(target.id, strategy: .deleteTasks)
                        localPendingDeleteList = nil
                    }
                }
                Button("取消", role: .cancel) {
                    localPendingDeleteList = nil
                }
            }
        } message: {
            if let target = localPendingDeleteList {
                let count = store.totalTaskCount(inList: target.id)
                Text(count > 0
                     ? "该清单下包含 \(count) 项待办（含已完成），请选择处理方式。"
                     : "该清单下暂无待办，确认删除后不可撤销。")
            }
        }
        .onAppear {
            Task {
                await notificationManager.refreshAuthorizationStatus()
                notificationManager.refreshLaunchAtLoginStatus()
            }
        }
        .onChange(of: notificationManager.config) { _, _ in
            Task {
                await notificationManager.reschedule(counts: store.counts)
            }
        }
    }

    // MARK: - Tab 1: Appearance & Themes

    private func appearanceTab(palette: AuroraPalette) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(ThemeCategory.allCases) { category in
                let styles = AppThemeStyle.styles(in: category)
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(category.title)（\(styles.count) 套）")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                        Text(category.subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(palette.mutedText)
                        Spacer()
                    }

                    LazyVGrid(
                        columns: category == .fresh
                            ? [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
                            : [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                        spacing: 10
                    ) {
                        ForEach(styles) { style in
                            ThemePreviewCard(
                                style: style,
                                isSelected: themeStyle == style,
                                previewScheme: style.recommendedAppearance == .light ? .light : .dark
                            ) {
                                withAnimation(.easeInOut(duration: 0.22)) {
                                    themeStyle = style
                                    appearanceMode = style.recommendedAppearance
                                }
                                store.showToast("已切换主题：\(style.name)")
                            }
                        }
                    }
                }
            }

            // Color Scheme + Visual Toggles
            VStack(spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("明暗外观模式")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                        Text("每套主题均独立精调深色与浅色配色方案")
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.mutedText)
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(AppearanceMode.allCases) { mode in
                            let active = appearanceMode == mode
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    appearanceMode = mode
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: mode.icon)
                                        .font(.system(size: 11))
                                    Text(mode.label)
                                        .font(.system(size: 11.5, weight: active ? .semibold : .regular))
                                }
                                .foregroundStyle(active ? palette.accent : palette.secondaryText)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(active ? palette.accentSoft : Color.clear, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(palette.cardHoverFill, in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
                }
                .padding(12)
                .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("背景光晕与科技网格特效")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                        Text("关闭后切换为更纯粹的纯色极简背景")
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.mutedText)
                    }
                    Spacer()
                    Toggle("", isOn: $enableAmbientGlow)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(palette.accent)
                }
                .padding(12)
                .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("顶部菜单栏精简图标模式（推荐刘海屏）")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                        Text("仅在顶部栏显示紧凑勾选图标与数字，减少占用宽度、避免被 MacBook 刘海遮挡")
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.mutedText)
                    }
                    Spacer()
                    Toggle("", isOn: $compactMenuBarIcon)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(palette.accentSecondary)
                }
                .padding(12)
                .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
            }
        }
    }

    // MARK: - Tab 2: List Management

    private func listsTab(palette: AuroraPalette) -> some View {
        let counts = store.counts

        return VStack(alignment: .leading, spacing: 14) {
            // Top Action & Delete Strategy Bar
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("自定义清单（共 \(store.lists.count) 个）")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(palette.primaryText)
                    Text("可随时新增、修改名称/图标/颜色、调整侧边栏排序或删除清单")
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.mutedText)
                }

                Spacer()

                Button {
                    localEditingList = nil
                    isLocalListEditorPresented = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                            .font(.system(size: 11.5, weight: .bold))
                        Text("新建清单")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(palette.accentGradient, in: Capsule())
                    .shadow(color: palette.accent.opacity(0.35), radius: 6, y: 2)
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))

            // Configurable Delete Policy
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("删除清单时的默认行为")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.primaryText)
                    Text("配置删除清单后如何处理其下的待办事项")
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.mutedText)
                }
                Spacer()
                Picker("", selection: deletePreferenceBinding) {
                    ForEach(ListDeletePreference.allCases) { pref in
                        Text(pref.label).tag(pref)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 210)
            }
            .padding(12)
            .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))

            // List Collection
            if store.lists.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 28))
                        .foregroundStyle(palette.accentGradient)
                    Text("当前没有自定义清单")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(palette.primaryText)
                    Text("点击右上角「新建清单」添加分类，或仅使用左侧智能视图管理待办")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.mutedText)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
                .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
                        .strokeBorder(palette.border, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                )
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(store.lists.enumerated()), id: \.element.id) { index, list in
                        let openCount = counts.count(for: list.id)
                        let totalCount = store.totalTaskCount(inList: list.id)
                        let tint = Color(hex: list.colorHex)

                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(tint.opacity(0.18))
                                    .frame(width: 32, height: 32)
                                Image(systemName: list.icon)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(tint)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(list.name)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(palette.primaryText)
                                Text("未完成 \(openCount) 项 · 共 \(totalCount) 项待办")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(palette.mutedText)
                            }

                            Spacer()

                            // Reorder Up / Down
                            HStack(spacing: 4) {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.18)) {
                                        store.moveList(list.id, offset: -1)
                                    }
                                } label: {
                                    Image(systemName: "chevron.up")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(index == 0 ? palette.mutedText.opacity(0.35) : palette.secondaryText)
                                        .frame(width: 24, height: 24)
                                        .background(palette.cardHoverFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .disabled(index == 0)
                                .help("上移清单")

                                Button {
                                    withAnimation(.easeInOut(duration: 0.18)) {
                                        store.moveList(list.id, offset: 1)
                                    }
                                } label: {
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(index == store.lists.count - 1 ? palette.mutedText.opacity(0.35) : palette.secondaryText)
                                        .frame(width: 24, height: 24)
                                        .background(palette.cardHoverFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .disabled(index == store.lists.count - 1)
                                .help("下移清单")
                            }

                            // Edit Button
                            Button {
                                localEditingList = list
                                isLocalListEditorPresented = true
                            } label: {
                                Text("编辑")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(palette.accent)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(palette.accentSoft, in: Capsule())
                            }
                            .buttonStyle(.plain)

                            // Delete Button
                            Button {
                                handleListDelete(list)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(palette.danger)
                                    .frame(width: 26, height: 26)
                                    .background(palette.danger.opacity(0.14), in: Circle())
                            }
                            .buttonStyle(.plain)
                            .help("删除清单「\(list.name)」")
                        }
                        .padding(11)
                        .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
                                .strokeBorder(palette.border, lineWidth: 1)
                        )
                    }
                }
            }
        }
    }

    private func handleListDelete(_ list: TodoList) {
        let pref = ListDeletePreference(rawValue: listDeletePrefRaw) ?? .ask
        switch pref {
        case .ask:
            localPendingDeleteList = list
        case .moveTasksToInbox:
            store.deleteList(list.id, strategy: .moveTasksToInbox)
        case .deleteTasks:
            store.deleteList(list.id, strategy: .deleteTasks)
        }
    }

    // MARK: - Tab 3: Global Quick Entry

    private func quickEntryTab(palette: AuroraPalette) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Master Toggle & Live Registration Status
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("启用全局快捷键悬浮速记")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(palette.primaryText)
                    Text("在任意 App 中按下热键立即弹出悬浮输入框，回车保存后自动返回原窗口，无需申请辅助功能权限")
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.mutedText)
                }

                Spacer()

                Toggle("", isOn: $hotKeyManager.config.isEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(palette.accent)
            }
            .padding(12)
            .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))

            // Registration Status Banner
            HStack(spacing: 8) {
                Image(systemName: hotKeyManager.isRegistered ? "checkmark.circle.fill" : (hotKeyManager.config.isEnabled ? "exclamationmark.triangle.fill" : "pause.circle.fill"))
                    .foregroundStyle(hotKeyManager.isRegistered ? palette.success : (hotKeyManager.config.isEnabled ? palette.danger : palette.mutedText))
                Text("热键状态：\(hotKeyManager.statusMessage)")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(palette.primaryText)
                Spacer()
                if hotKeyManager.config.isEnabled && !hotKeyManager.isRegistered {
                    Button("重新注册") {
                        hotKeyManager.reregister()
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .buttonStyle(.plain)
                }
            }
            .padding(11)
            .background(
                (hotKeyManager.isRegistered ? palette.success : (hotKeyManager.config.isEnabled ? palette.danger : palette.mutedText)).opacity(0.12),
                in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
                    .strokeBorder((hotKeyManager.isRegistered ? palette.success : palette.border).opacity(0.45), lineWidth: 1)
            )

            // Shortcut Preset Picker
            VStack(alignment: .leading, spacing: 8) {
                Text("选择全局呼出快捷键（若与其他软件冲突可一键更换）")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(palette.primaryText)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(QuickEntryShortcutPreset.allCases) { preset in
                        let selected = hotKeyManager.config.preset == preset
                        Button {
                            hotKeyManager.config.preset = preset
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.displayLabel)
                                        .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                                        .foregroundStyle(selected ? palette.accent : palette.primaryText)
                                    Text(preset.descriptionText)
                                        .font(.system(size: 11))
                                        .foregroundStyle(palette.mutedText)
                                }
                                Spacer()
                                if selected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(palette.accent)
                                }
                            }
                            .padding(11)
                            .background(selected ? palette.accentSoft : palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
                                    .strokeBorder(selected ? palette.accentBorder : palette.border, lineWidth: selected ? 1.3 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .disabled(!hotKeyManager.config.isEnabled)
            .opacity(hotKeyManager.config.isEnabled ? 1.0 : 0.45)

            // Default Target & Close-After-Save
            VStack(spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("速记默认归属位置")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                        Text("呼出速记框时默认选中的待办目标，录入时仍可随时切换")
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.mutedText)
                    }
                    Spacer()
                    Picker("", selection: $hotKeyManager.config.defaultTarget) {
                        ForEach(QuickEntryDefaultTarget.allCases) { target in
                            Text(target.displayName).tag(target)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 150)
                }
                .padding(12)
                .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("回车保存后自动关闭并返回原窗口")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                        Text("无论此开关如何，随时可按 ⌘↩ 连续录入多条，按 Esc 立即关闭")
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.mutedText)
                    }
                    Spacer()
                    Toggle("", isOn: $hotKeyManager.config.closeAfterSave)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(palette.accentSecondary)
                }
                .padding(12)
                .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
            }
            .disabled(!hotKeyManager.config.isEnabled)
            .opacity(hotKeyManager.config.isEnabled ? 1.0 : 0.45)
        }
    }

    // MARK: - Tab 4: Daily Reminders

    private func remindersTab(palette: AuroraPalette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("系统通知权限状态")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                Spacer()
                permissionBadge(palette: palette)
            }
            .padding(12)
            .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))

            if notificationManager.authorizationStatus == .denied {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(palette.danger)
                    Text("系统通知权限已关闭，请前往「系统设置 → 通知 → TodoList」开启横幅提醒。")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.primaryText)
                    Spacer()
                    Button("打开系统设置") {
                        notificationManager.openSystemNotificationSettings()
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .buttonStyle(.plain)
                }
                .padding(11)
                .background(palette.danger.opacity(0.14), in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.danger.opacity(0.4), lineWidth: 1))
            } else if notificationManager.authorizationStatus == .notDetermined {
                HStack(spacing: 10) {
                    Image(systemName: "bell.circle.fill")
                        .foregroundStyle(palette.warning)
                    Text("尚未授权系统通知，点击右侧按钮允许 TodoList 弹出右上角提醒。")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.primaryText)
                    Spacer()
                    Button("立即授权") {
                        Task {
                            _ = await notificationManager.requestAuthorization()
                            await notificationManager.reschedule(counts: store.counts)
                        }
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .buttonStyle(.plain)
                }
                .padding(11)
                .background(palette.warning.opacity(0.14), in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.warning.opacity(0.4), lineWidth: 1))
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("开启每日定时提醒")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(palette.primaryText)
                    Text("每天按设定时间在右上角弹出横幅提醒，点击通知直达「今天」视图")
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.mutedText)
                }
                Spacer()
                Toggle("", isOn: $notificationManager.config.isMasterEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(palette.accent)
            }
            .padding(12)
            .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))

            slotRow(
                icon: "sun.max.fill",
                iconColor: Color(hex: "#F59E0B"),
                title: "午间检查提醒",
                subtitle: "检查上午进度与下午重点待办",
                slot: $notificationManager.config.noon,
                palette: palette
            )
            .disabled(!notificationManager.config.isMasterEnabled)
            .opacity(notificationManager.config.isMasterEnabled ? 1.0 : 0.45)

            slotRow(
                icon: "moon.stars.fill",
                iconColor: palette.accent,
                title: "晚间复盘提醒",
                subtitle: "收尾今日待办并规划明日清单",
                slot: $notificationManager.config.evening,
                palette: palette
            )
            .disabled(!notificationManager.config.isMasterEnabled)
            .opacity(notificationManager.config.isMasterEnabled ? 1.0 : 0.45)

            HStack {
                Image(systemName: "menubar.rectangle")
                    .font(.system(size: 15))
                    .foregroundStyle(palette.accentSecondary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text("开机自动启动（常驻右上角菜单栏）")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.primaryText)
                    Text("重启 Mac 后自动在顶部状态栏待命并随时快速记待办")
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.mutedText)
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { notificationManager.launchAtLoginEnabled },
                    set: { notificationManager.setLaunchAtLogin($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(palette.accentSecondary)
            }
            .padding(12)
            .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))

            if let err = notificationManager.lastError {
                Text(err)
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.danger)
            }
        }
    }

    // MARK: - Tab 3: Storage & Backup

    private func storageTab(palette: AuroraPalette) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("本地 SQLite 数据库位置", systemImage: "internaldrive.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.primaryText)
                    Spacer()
                    Button {
                        let url = URL(fileURLWithPath: store.repository.database.path)
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    } label: {
                        Label("在 Finder 中显示", systemImage: "folder")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.accent)
                    }
                    .buttonStyle(.plain)
                }

                Text(store.repository.database.path)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(palette.secondaryText)
                    .textSelection(.enabled)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(palette.cardHoverFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                Text("启用了 SQLite WAL 日志模式与外键约束；升级或重新安装 TodoList.app 不会丢失本地数据。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.mutedText)
            }
            .padding(14)
            .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))

            VStack(alignment: .leading, spacing: 10) {
                Text("导出与数据迁移")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.primaryText)

                HStack(spacing: 10) {
                    backupActionCard(
                        icon: "doc.text.fill",
                        title: "导出 Markdown",
                        subtitle: "标准复选框 .md 文档",
                        tint: palette.accent,
                        palette: palette
                    ) {
                        BackupFileManager.exportMarkdown(store: store)
                    }

                    backupActionCard(
                        icon: "square.and.arrow.up.fill",
                        title: "导出 JSON 备份",
                        subtitle: "全量快照，适合跨机迁移",
                        tint: palette.accentSecondary,
                        palette: palette
                    ) {
                        BackupFileManager.exportJSON(store: store)
                    }

                    backupActionCard(
                        icon: "square.and.arrow.down.fill",
                        title: "从 JSON 恢复",
                        subtitle: "支持合并导入或覆盖恢复",
                        tint: palette.success,
                        palette: palette
                    ) {
                        BackupFileManager.importJSON(store: store)
                    }
                }
            }
        }
    }

    private func backupActionCard(
        icon: String,
        title: String,
        subtitle: String,
        tint: Color,
        palette: AuroraPalette,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.mutedText)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func permissionBadge(palette: AuroraPalette) -> some View {
        switch notificationManager.authorizationStatus {
        case .authorized, .provisional:
            Label("通知已授权", systemImage: "checkmark.circle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.success)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(palette.success.opacity(0.16), in: Capsule())
        case .denied:
            Label("权限未开", systemImage: "xmark.circle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.danger)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(palette.danger.opacity(0.16), in: Capsule())
        default:
            Label("待授权", systemImage: "clock.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.warning)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(palette.warning.opacity(0.16), in: Capsule())
        }
    }

    private func slotRow(
        icon: String,
        iconColor: Color,
        title: String,
        subtitle: String,
        slot: Binding<ReminderSlot>,
        palette: AuroraPalette
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundStyle(iconColor)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.mutedText)
            }

            Spacer()

            DatePicker(
                "",
                selection: Binding(
                    get: {
                        Calendar.current.date(from: DateComponents(hour: slot.wrappedValue.hour, minute: slot.wrappedValue.minute)) ?? Date()
                    },
                    set: { newDate in
                        let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                        slot.wrappedValue.hour = comps.hour ?? slot.wrappedValue.hour
                        slot.wrappedValue.minute = comps.minute ?? slot.wrappedValue.minute
                    }
                ),
                displayedComponents: .hourAndMinute
            )
            .labelsHidden()
            .datePickerStyle(.stepperField)
            .frame(width: 82)
            .disabled(!slot.wrappedValue.isEnabled)

            Toggle("", isOn: slot.isEnabled)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(palette.accent)
        }
        .padding(12)
        .background(palette.cardFill, in: RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
                .strokeBorder(slot.wrappedValue.isEnabled ? palette.accentBorder.opacity(0.55) : palette.border, lineWidth: 1)
        )
    }
}

private struct ThemePreviewCard: View {
    let style: AppThemeStyle
    let isSelected: Bool
    let previewScheme: ColorScheme
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        let previewPalette = AuroraPalette(style: style, colorScheme: previewScheme)

        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                // Miniature Live UI Preview Thumbnail
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: max(5, style.cardCornerRadius - 3), style: .continuous)
                        .fill(previewPalette.baseBackground)

                    RadialGradient(
                        colors: [previewPalette.glowColors.topLeft.opacity(previewPalette.isDark ? 0.35 : 0.22), .clear],
                        center: .topLeading,
                        startRadius: 2,
                        endRadius: 85
                    )
                    .clipShape(RoundedRectangle(cornerRadius: max(5, style.cardCornerRadius - 3), style: .continuous))

                    RadialGradient(
                        colors: [previewPalette.glowColors.bottomRight.opacity(previewPalette.isDark ? 0.30 : 0.18), .clear],
                        center: .bottomTrailing,
                        startRadius: 2,
                        endRadius: 80
                    )
                    .clipShape(RoundedRectangle(cornerRadius: max(5, style.cardCornerRadius - 3), style: .continuous))

                    // Mini 3-column layout skeleton
                    HStack(spacing: 4) {
                        // Mini sidebar
                        VStack(alignment: .leading, spacing: 4) {
                            RoundedRectangle(cornerRadius: 2).fill(previewPalette.accent).frame(width: 24, height: 4)
                            RoundedRectangle(cornerRadius: 2).fill(previewPalette.mutedText.opacity(0.45)).frame(width: 20, height: 3)
                            RoundedRectangle(cornerRadius: 2).fill(previewPalette.mutedText.opacity(0.35)).frame(width: 22, height: 3)
                            Spacer()
                            RoundedRectangle(cornerRadius: 2).fill(previewPalette.accentGradient).frame(height: 3)
                        }
                        .padding(5)
                        .frame(width: 42)
                        .background(previewPalette.sidebarSurface, in: RoundedRectangle(cornerRadius: 4, style: .continuous))

                        // Mini task cards
                        VStack(spacing: 4) {
                            HStack(spacing: 4) {
                                Circle().fill(previewPalette.success).frame(width: 6, height: 6)
                                RoundedRectangle(cornerRadius: 2).fill(previewPalette.primaryText.opacity(0.8)).frame(height: 4)
                            }
                            .padding(5)
                            .background(previewPalette.activeCardGradient, in: RoundedRectangle(cornerRadius: max(3, style.cardCornerRadius - 6), style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: max(3, style.cardCornerRadius - 6), style: .continuous).strokeBorder(previewPalette.accentBorder, lineWidth: 0.7))

                            HStack(spacing: 4) {
                                Circle().stroke(previewPalette.accent, lineWidth: 1).frame(width: 6, height: 6)
                                RoundedRectangle(cornerRadius: 2).fill(previewPalette.primaryText.opacity(0.55)).frame(height: 4)
                            }
                            .padding(5)
                            .background(previewPalette.cardFill, in: RoundedRectangle(cornerRadius: max(3, style.cardCornerRadius - 6), style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: max(3, style.cardCornerRadius - 6), style: .continuous).strokeBorder(previewPalette.border, lineWidth: 0.6))

                            Spacer(minLength: 0)
                        }
                    }
                    .padding(6)
                }
                .frame(height: 68)
                .overlay(
                    RoundedRectangle(cornerRadius: max(5, style.cardCornerRadius - 3), style: .continuous)
                        .strokeBorder(isSelected ? previewPalette.accent : previewPalette.border, lineWidth: isSelected ? 1.4 : 0.8)
                )

                // Title & Checkmark
                HStack(spacing: 4) {
                    Text(style.name)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(previewPalette.primaryText)
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(previewPalette.accent)
                    }
                }

                Text(style.subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(previewPalette.mutedText)
                    .lineLimit(1)

                // Swatch dots
                HStack(spacing: 5) {
                    ForEach(style.previewSwatches, id: \.self) { hex in
                        Circle()
                            .fill(Color(hex: hex))
                            .frame(width: 10, height: 10)
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 0.6))
                    }
                    Spacer()
                    Text(style.badgeCode)
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(previewPalette.accent)
                }
            }
            .padding(10)
            .background(
                isSelected ? previewPalette.activeCardGradient : LinearGradient(colors: [previewPalette.cardFill], startPoint: .top, endPoint: .bottom),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isSelected ? previewPalette.accent : (isHovered ? previewPalette.accentBorder : previewPalette.border), lineWidth: isSelected ? 1.5 : 1)
            )
            .shadow(color: isSelected ? previewPalette.accent.opacity(0.22) : .clear, radius: 10, y: 2)
            .scaleEffect(isHovered ? 1.015 : 1.0)
            .animation(.easeOut(duration: 0.15), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
