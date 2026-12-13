import AppKit
import SwiftUI
import TodoCore

final class TodoAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep running in the macOS menu bar after closing the main window
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            NotificationCenter.default.post(name: .todoReopenMainWindow, object: nil)
        }
        NSApp.activate(ignoringOtherApps: true)
        return true
    }
}

extension Notification.Name {
    static let todoReopenMainWindow = Notification.Name("TodoList.ReopenMainWindow")
}

@main
struct TodoListApp: App {
    @NSApplicationDelegateAdaptor(TodoAppDelegate.self) private var appDelegate
    @State private var store = TodoStore.makeDefault()
    @State private var notificationManager = NotificationManager.shared
    @State private var hotKeyManager = GlobalHotKeyManager.shared
    @AppStorage("appThemeStyle") private var themeStyleRaw: String = AppThemeStyle.aurora.rawValue
    @AppStorage("appearanceMode") private var appearanceRaw: String = AppearanceMode.dark.rawValue
    @AppStorage("enableAmbientGlow") private var enableAmbientGlow: Bool = true
    @AppStorage("compactMenuBarIcon") private var compactMenuBarIcon: Bool = true
    @Environment(\.openWindow) private var openWindow

    private var themeBinding: Binding<AppThemeStyle> {
        Binding(
            get: { AppThemeStyle(rawValue: themeStyleRaw) ?? .aurora },
            set: { themeStyleRaw = $0.rawValue }
        )
    }

    private var currentTheme: AppThemeStyle {
        AppThemeStyle(rawValue: themeStyleRaw) ?? .aurora
    }

    private var appearanceBinding: Binding<AppearanceMode> {
        Binding(
            get: { AppearanceMode(rawValue: appearanceRaw) ?? .dark },
            set: { appearanceRaw = $0.rawValue }
        )
    }

    private var currentAppearance: AppearanceMode {
        AppearanceMode(rawValue: appearanceRaw) ?? .dark
    }

    var body: some Scene {
        Window("TodoList", id: "main") {
            MainWorkspaceView(
                store: store,
                notificationManager: notificationManager,
                hotKeyManager: hotKeyManager,
                themeStyle: themeBinding,
                appearanceMode: appearanceBinding,
                enableAmbientGlow: $enableAmbientGlow,
                compactMenuBarIcon: $compactMenuBarIcon
            )
            .preferredColorScheme(currentAppearance.preferredColorScheme)
            .environment(\.appThemeStyle, currentTheme)
            .environment(\.enableAmbientGlow, enableAmbientGlow)
            .frame(minWidth: 880, minHeight: 560)
            .onAppear {
                notificationManager.start(with: store.counts)
                QuickEntryPanelController.shared.configure(store: store) {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                hotKeyManager.start {
                    QuickEntryPanelController.shared.toggle()
                }
            }
            .onChange(of: store.tasks) { _, _ in
                Task {
                    await notificationManager.reschedule(counts: store.counts)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .todoReopenMainWindow)) { _ in
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
            .onReceive(NotificationCenter.default.publisher(for: .todoOpenTodayFromNotification)) { _ in
                store.selection = .smart(.today)
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
        }
        .defaultSize(width: 1100, height: 690)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("呼出悬浮速记面板 (\(hotKeyManager.config.preset.displayLabel))") {
                    QuickEntryPanelController.shared.toggle()
                }

                Divider()

                Button("新建待办") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                    store.triggerQuickAddFocus()
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("新建清单...") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                    store.presentNewListSheet()
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])

                Divider()

                Button("导出 Markdown (.md)...") {
                    BackupFileManager.exportMarkdown(store: store)
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])

                Button("导出 JSON 备份 (.json)...") {
                    BackupFileManager.exportJSON(store: store)
                }

                Button("从 JSON 备份恢复...") {
                    BackupFileManager.importJSON(store: store)
                }
            }

            CommandGroup(replacing: .undoRedo) {
                Button(store.canUndo ? "撤销：\(store.undoActionTitle)" : "撤销") {
                    if let textView = NSApp.keyWindow?.firstResponder as? NSTextView,
                       textView.undoManager?.canUndo == true {
                        NSApp.sendAction(Selector(("undo:")), to: nil, from: nil)
                    } else if store.canUndo {
                        store.undo()
                    }
                }
                .keyboardShortcut("z", modifiers: .command)

                Button(store.canRedo ? "重做：\(store.redoActionTitle)" : "重做") {
                    if let textView = NSApp.keyWindow?.firstResponder as? NSTextView,
                       textView.undoManager?.canRedo == true {
                        NSApp.sendAction(Selector(("redo:")), to: nil, from: nil)
                    } else if store.canRedo {
                        store.redo()
                    }
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
            }

            CommandGroup(after: .appSettings) {
                Button("设置（主题 / 定时提醒 / 备份）...") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                    store.openSettings(tab: .appearance)
                }
                .keyboardShortcut(",", modifiers: .command)
            }

            CommandMenu("主题") {
                Section("自然小清新") {
                    ForEach(AppThemeStyle.styles(in: .fresh)) { style in
                        Button {
                            themeStyleRaw = style.rawValue
                            appearanceRaw = style.recommendedAppearance.rawValue
                            store.showToast("已切换主题：\(style.name)")
                        } label: {
                            if currentTheme == style {
                                Label(style.name, systemImage: "checkmark")
                            } else {
                                Text(style.name)
                            }
                        }
                    }
                }
                Section("科技未来风") {
                    ForEach(AppThemeStyle.styles(in: .tech)) { style in
                        Button {
                            themeStyleRaw = style.rawValue
                            appearanceRaw = style.recommendedAppearance.rawValue
                            store.showToast("已切换主题：\(style.name)")
                        } label: {
                            if currentTheme == style {
                                Label(style.name, systemImage: "checkmark")
                            } else {
                                Text(style.name)
                            }
                        }
                    }
                }
                Divider()
                ForEach(AppearanceMode.allCases) { mode in
                    Button {
                        appearanceRaw = mode.rawValue
                    } label: {
                        if currentAppearance == mode {
                            Label("外观：\(mode.label)", systemImage: "checkmark")
                        } else {
                            Text("外观：\(mode.label)")
                        }
                    }
                }
            }

            CommandMenu("导航") {
                Button("收集箱") { store.selection = .smart(.inbox) }
                    .keyboardShortcut("1", modifiers: .command)
                Button("今天") { store.selection = .smart(.today) }
                    .keyboardShortcut("2", modifiers: .command)
                Button("即将到来") { store.selection = .smart(.upcoming) }
                    .keyboardShortcut("3", modifiers: .command)
                Button("全部待办") { store.selection = .smart(.all) }
                    .keyboardShortcut("4", modifiers: .command)
                Button("已完成") { store.selection = .smart(.completed) }
                    .keyboardShortcut("5", modifiers: .command)
                Divider()
                Button("搜索待办") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                    store.triggerSearchFocus()
                }
                .keyboardShortcut("f", modifiers: .command)
            }
        }

        MenuBarExtra {
            MenuBarPopoverView(
                store: store,
                notificationManager: notificationManager,
                appearanceMode: appearanceBinding
            )
            .preferredColorScheme(currentAppearance.preferredColorScheme)
            .environment(\.appThemeStyle, currentTheme)
            .environment(\.enableAmbientGlow, enableAmbientGlow)
        } label: {
            let todayCount = store.counts.count(for: .today)
            if compactMenuBarIcon {
                HStack(spacing: 3) {
                    Image(systemName: todayCount > 0 ? "checkmark.circle.fill" : "checkmark.circle")
                    if todayCount > 0 {
                        Text("\(todayCount)")
                            .monospacedDigit()
                    }
                }
            } else {
                HStack(spacing: 4) {
                    Image(systemName: todayCount > 0 ? "checkmark.circle.fill" : "checkmark.circle")
                    Text(todayCount > 0 ? "\(todayCount)" : "ToDo")
                        .monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}
