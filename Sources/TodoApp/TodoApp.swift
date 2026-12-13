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
    @AppStorage("appearanceMode") private var appearanceRaw: String = AppearanceMode.dark.rawValue
    @Environment(\.openWindow) private var openWindow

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
                appearanceMode: appearanceBinding
            )
                .preferredColorScheme(currentAppearance.preferredColorScheme)
                .frame(minWidth: 880, minHeight: 560)
                .onAppear {
                    notificationManager.start(with: store.counts)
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
        .defaultSize(width: 1080, height: 680)
        .commands {
            CommandGroup(replacing: .newItem) {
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

            CommandGroup(after: .appSettings) {
                Button("定时提醒设置 (12:00 / 20:00)...") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                    store.isReminderSettingsPresented = true
                }
                .keyboardShortcut(",", modifiers: .command)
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
        } label: {
            let todayCount = store.counts.count(for: .today)
            HStack(spacing: 4) {
                Image(systemName: todayCount > 0 ? "checkmark.circle.fill" : "checkmark.circle")
                Text(todayCount > 0 ? "\(todayCount)" : "ToDo")
                    .monospacedDigit()
            }
        }
        .menuBarExtraStyle(.window)
    }
}
