import AppKit
import Foundation
import Observation
import ServiceManagement
import TodoCore
import UserNotifications

extension Notification.Name {
    static let todoOpenTodayFromNotification = Notification.Name("TodoList.OpenTodayFromNotification")
}

@MainActor
@Observable
public final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    public static let shared = NotificationManager()

    private static let configStorageKey = "TodoList.ReminderConfig.v1"

    public var config: ReminderConfig {
        didSet {
            saveConfig()
        }
    }

    public var authorizationStatus: UNAuthorizationStatus = .notDetermined
    public var launchAtLoginEnabled: Bool = false
    public var lastError: String?

    public var isRunningInsideAppBundle: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    private override init() {
        if let data = UserDefaults.standard.data(forKey: Self.configStorageKey),
           let decoded = try? JSONDecoder().decode(ReminderConfig.self, from: data) {
            self.config = decoded
        } else {
            self.config = .default
        }
        super.init()
        refreshLaunchAtLoginStatus()
    }

    public func start(with counts: ViewCounts) {
        guard isRunningInsideAppBundle else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        Task {
            await refreshAuthorizationStatus()
            if authorizationStatus == .notDetermined && config.isMasterEnabled {
                await requestAuthorization()
            }
            await reschedule(counts: counts)
        }
    }

    public func refreshAuthorizationStatus() async {
        guard isRunningInsideAppBundle else { return }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    @discardableResult
    public func requestAuthorization() async -> Bool {
        guard isRunningInsideAppBundle else { return false }
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            await refreshAuthorizationStatus()
            return granted
        } catch {
            lastError = "请求通知权限失败：\(error.localizedDescription)"
            return false
        }
    }

    public func reschedule(counts: ViewCounts) async {
        guard isRunningInsideAppBundle else { return }
        let center = UNUserNotificationCenter.current()
        let ids = config.allSlots.map(\.notificationIdentifier)
        center.removePendingNotificationRequests(withIdentifiers: ids)

        guard config.isMasterEnabled else { return }
        await refreshAuthorizationStatus()
        guard authorizationStatus == .authorized || authorizationStatus == .provisional else { return }

        for slot in config.activeSlots {
            let built = ReminderContentBuilder.makeContent(for: slot, counts: counts)
            let content = UNMutableNotificationContent()
            content.title = built.title
            content.body = built.body
            content.sound = .default

            var dateComponents = DateComponents()
            dateComponents.hour = slot.hour
            dateComponents.minute = slot.minute

            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
            let request = UNNotificationRequest(
                identifier: slot.notificationIdentifier,
                content: content,
                trigger: trigger
            )
            do {
                try await center.add(request)
            } catch {
                lastError = "注册定时提醒失败：\(error.localizedDescription)"
            }
        }
    }

    public func sendTestNotification(counts: ViewCounts) async -> Bool {
        guard isRunningInsideAppBundle else {
            lastError = "请从已打包的 TodoList.app 运行以发送系统通知"
            return false
        }
        await refreshAuthorizationStatus()
        if authorizationStatus == .notDetermined {
            _ = await requestAuthorization()
        }
        guard authorizationStatus == .authorized || authorizationStatus == .provisional else {
            lastError = "系统通知权限未开启，请点击「前往系统设置」允许 TodoList 发送通知"
            return false
        }

        let built = ReminderContentBuilder.makeTestContent(config: config, counts: counts)
        let content = UNMutableNotificationContent()
        content.title = built.title
        content.body = built.body
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1.0, repeats: false)
        let request = UNNotificationRequest(
            identifier: "todolist.reminder.test.\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        do {
            try await UNUserNotificationCenter.current().add(request)
            return true
        } catch {
            lastError = "发送测试提醒失败：\(error.localizedDescription)"
            return false
        }
    }

    public func openSystemNotificationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Launch at Login (SMAppService)

    public func refreshLaunchAtLoginStatus() {
        guard isRunningInsideAppBundle else {
            launchAtLoginEnabled = false
            return
        }
        launchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        guard isRunningInsideAppBundle else { return }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refreshLaunchAtLoginStatus()
        } catch {
            refreshLaunchAtLoginStatus()
            lastError = "更新开机自启失败：\(error.localizedDescription)"
        }
    }

    private func saveConfig() {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: Self.configStorageKey)
        }
    }

    // MARK: - UNUserNotificationCenterDelegate

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show top-right banner and play sound even when TodoList is currently active
        completionHandler([.banner, .sound, .list])
    }

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        Task { @MainActor in
            NotificationCenter.default.post(name: .todoOpenTodayFromNotification, object: nil)
        }
        completionHandler()
    }
}
