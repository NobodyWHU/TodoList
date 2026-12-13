import SwiftUI
import TodoCore

public struct QuickEntryPanelView: View {
    @AppStorage("appThemeStyle") private var themeStyleRaw: String = AppThemeStyle.aurora.rawValue
    @AppStorage("appearanceMode") private var appearanceRaw: String = AppearanceMode.dark.rawValue
    @AppStorage("enableAmbientGlow") private var enableAmbientGlow: Bool = true
    @Environment(\.colorScheme) private var systemColorScheme

    let store: TodoStore
    let hotKeyManager: GlobalHotKeyManager
    let onDismiss: () -> Void
    let onOpenMainWindow: () -> Void

    @State private var title: String = ""
    @State private var notes: String = ""
    @State private var showNotes: Bool = false
    @State private var targetSelection: NavigationSelection
    @State private var priority: TaskPriority = .none
    @State private var savedBanner: String?

    @FocusState private var isTitleFocused: Bool

    public init(
        store: TodoStore,
        hotKeyManager: GlobalHotKeyManager,
        onDismiss: @escaping () -> Void,
        onOpenMainWindow: @escaping () -> Void
    ) {
        self.store = store
        self.hotKeyManager = hotKeyManager
        self.onDismiss = onDismiss
        self.onOpenMainWindow = onOpenMainWindow
        let defaultNav: NavigationSelection = (hotKeyManager.config.defaultTarget == .today)
            ? .smart(.today)
            : .smart(.inbox)
        _targetSelection = State(initialValue: defaultNav)
    }

    private var themeStyle: AppThemeStyle {
        AppThemeStyle(rawValue: themeStyleRaw) ?? .aurora
    }

    private var appearanceMode: AppearanceMode {
        AppearanceMode(rawValue: appearanceRaw) ?? .dark
    }

    private var effectiveColorScheme: ColorScheme {
        appearanceMode.preferredColorScheme ?? systemColorScheme
    }

    public var body: some View {
        let palette = AuroraPalette(style: themeStyle, colorScheme: effectiveColorScheme)
        let corner = max(14, palette.cornerRadius + 4)

        ZStack {
            AuroraBackgroundView()
                .environment(\.appThemeStyle, themeStyle)
                .environment(\.enableAmbientGlow, enableAmbientGlow)
                .environment(\.colorScheme, effectiveColorScheme)

            VStack(spacing: 0) {
                // Hero Input Row
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(palette.accentGradient)
                            .frame(width: 30, height: 30)
                            .shadow(color: palette.accent.opacity(0.45), radius: 7)
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    TextField("快速记录一条待办事项...", text: $title)
                        .textFieldStyle(.plain)
                        .font(.system(size: 16.5, weight: .medium))
                        .foregroundStyle(palette.primaryText)
                        .focused($isTitleFocused)
                        .onSubmit {
                            saveTask(keepOpen: !hotKeyManager.config.closeAfterSave)
                        }

                    if let savedBanner {
                        Text(savedBanner)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.success)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(palette.success.opacity(0.16), in: Capsule())
                            .transition(.opacity)
                    } else {
                        Text(hotKeyManager.config.preset.displayLabel)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.mutedText)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)

                // Optional Notes Row
                if showNotes {
                    Divider().overlay(palette.border)
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "note.text")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.mutedText)
                            .padding(.top, 3)
                        TextField("补充备注信息（可选）...", text: $notes, axis: .vertical)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                            .foregroundStyle(palette.secondaryText)
                            .lineLimit(1...3)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(palette.cardFill.opacity(0.55))
                }

                Divider().overlay(palette.border)

                // Context Picker & Action Bar
                HStack(spacing: 8) {
                    // Target Quick Pills: Today / Inbox / Custom List Menu
                    targetPill(.smart(.today), label: "今天", icon: "sparkles", palette: palette)
                    targetPill(.smart(.inbox), label: "收集箱", icon: "tray.fill", palette: palette)

                    if !store.lists.isEmpty {
                        Menu {
                            ForEach(store.lists) { list in
                                Button {
                                    targetSelection = .list(list.id)
                                } label: {
                                    Label(list.name, systemImage: list.icon)
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: selectedList?.icon ?? "folder")
                                    .font(.system(size: 11))
                                Text(selectedList?.name ?? "清单")
                                    .font(.system(size: 11.5, weight: selectedList != nil ? .semibold : .regular))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(selectedList != nil ? palette.accent : palette.secondaryText)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(selectedList != nil ? palette.accentSoft : palette.cardFill, in: Capsule())
                            .overlay(Capsule().strokeBorder(selectedList != nil ? palette.accentBorder : palette.border, lineWidth: 1))
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }

                    // Priority Cycler Pill
                    Button {
                        cyclePriority()
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "flag.fill")
                                .font(.system(size: 10))
                            Text(priority == .none ? "优先级" : priority.badgeLabel)
                                .font(.system(size: 11.5, weight: priority == .none ? .regular : .bold, design: .monospaced))
                        }
                        .foregroundStyle(priority == .none ? palette.secondaryText : palette.priorityColor(priority.rawValue))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            priority == .none ? palette.cardFill : palette.priorityColor(priority.rawValue).opacity(0.16),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                priority == .none ? palette.border : palette.priorityColor(priority.rawValue).opacity(0.6),
                                lineWidth: 1
                            )
                        )
                    }
                    .buttonStyle(.plain)
                    .help("点击循环切换优先级")

                    // Notes Toggle
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            showNotes.toggle()
                        }
                    } label: {
                        Image(systemName: "note.text")
                            .font(.system(size: 11.5))
                            .foregroundStyle(showNotes ? palette.accent : palette.mutedText)
                            .padding(6)
                            .background(showNotes ? palette.accentSoft : palette.cardFill, in: Circle())
                            .overlay(Circle().strokeBorder(showNotes ? palette.accentBorder : palette.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .help("展开/收起备注")

                    Spacer(minLength: 4)

                    // Open Main Window shortcut
                    Button(action: onOpenMainWindow) {
                        Image(systemName: "macwindow")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.mutedText)
                            .padding(6)
                            .background(palette.cardFill, in: Circle())
                            .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .help("打开主工作台")

                    // Save & Keep Open (⌘↩)
                    Button {
                        saveTask(keepOpen: true)
                    } label: {
                        Text("连录 ⌘↩")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.secondaryText)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(palette.cardFill, in: Capsule())
                            .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    // Primary Save Button (↩)
                    Button {
                        saveTask(keepOpen: !hotKeyManager.config.closeAfterSave)
                    } label: {
                        HStack(spacing: 4) {
                            Text("添加")
                                .font(.system(size: 12, weight: .semibold))
                            Text("↩")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(palette.accentGradient, in: Capsule())
                        .shadow(color: palette.accent.opacity(0.35), radius: 6, y: 1)
                    }
                    .buttonStyle(.plain)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(palette.sidebarSurface.opacity(0.88))
            }
        }
        .frame(width: 580)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .strokeBorder(palette.accentBorder, lineWidth: 1.2)
        )
        .preferredColorScheme(effectiveColorScheme)
        .onAppear {
            DispatchQueue.main.async {
                isTitleFocused = true
            }
        }
    }

    private var selectedList: TodoList? {
        guard case .list(let lid) = targetSelection else { return nil }
        return store.lists.first { $0.id == lid }
    }

    private func targetPill(_ target: NavigationSelection, label: String, icon: String, palette: AuroraPalette) -> some View {
        let active = (targetSelection == target)
        return Button {
            targetSelection = target
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10.5))
                Text(label)
                    .font(.system(size: 11.5, weight: active ? .semibold : .regular))
            }
            .foregroundStyle(active ? palette.accent : palette.secondaryText)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(active ? palette.accentSoft : palette.cardFill, in: Capsule())
            .overlay(Capsule().strokeBorder(active ? palette.accentBorder : palette.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func cyclePriority() {
        switch priority {
        case .none: priority = .high
        case .high: priority = .medium
        case .medium: priority = .low
        case .low: priority = .none
        }
    }

    private func saveTask(keepOpen: Bool) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let created = store.createTask(
            title: trimmed,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            targetSelection: targetSelection,
            priority: priority
        )
        guard created != nil else { return }

        if keepOpen {
            title = ""
            notes = ""
            priority = .none
            isTitleFocused = true
            withAnimation { savedBanner = "✓ 已添加，继续录入" }
            Task {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                await MainActor.run {
                    withAnimation { savedBanner = nil }
                }
            }
        } else {
            store.showToast("已快速添加：\(trimmed)")
            onDismiss()
        }
    }
}
