import Carbon.HIToolbox
import Foundation
import Observation
import TodoCore

private let quickEntryHotKeySignature: OSType = 0x54445145 // "TDQE"
private let quickEntryHotKeyID: UInt32 = 1

private func quickEntryHotKeyHandler(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event else { return OSStatus(eventNotHandledErr) }
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    guard status == noErr,
          hotKeyID.signature == quickEntryHotKeySignature,
          hotKeyID.id == quickEntryHotKeyID else {
        return OSStatus(eventNotHandledErr)
    }

    Task { @MainActor in
        GlobalHotKeyManager.shared.handleHotKeyTriggered()
    }
    return noErr
}

@MainActor
@Observable
public final class GlobalHotKeyManager {
    public static let shared = GlobalHotKeyManager()

    private static let storageKey = "TodoList.QuickEntryConfig.v1"

    public var config: QuickEntryConfig {
        didSet {
            saveConfig()
            reregister()
        }
    }

    public var isRegistered: Bool = false
    public var statusMessage: String = "未注册"
    public var onTrigger: (() -> Void)?

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRef: EventHotKeyRef?

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(QuickEntryConfig.self, from: data) {
            self.config = decoded
        } else {
            self.config = .default
        }
        installHandlerIfNeeded()
    }

    public func start(onTrigger: @escaping () -> Void) {
        self.onTrigger = onTrigger
        installHandlerIfNeeded()
        reregister()
    }

    public func handleHotKeyTriggered() {
        guard config.isEnabled else { return }
        onTrigger?()
    }

    public func reregister() {
        unregisterCurrentHotKey()

        guard config.isEnabled else {
            isRegistered = false
            statusMessage = "已关闭"
            return
        }

        installHandlerIfNeeded()

        let hotKeyID = EventHotKeyID(signature: quickEntryHotKeySignature, id: quickEntryHotKeyID)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            config.preset.carbonKeyCode,
            config.preset.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )

        if status == noErr, let ref {
            hotKeyRef = ref
            isRegistered = true
            statusMessage = "已激活 · \(config.preset.displayLabel)"
        } else {
            hotKeyRef = nil
            isRegistered = false
            statusMessage = "注册冲突（\(config.preset.displayLabel) 可能被其他软件占用，请换一个快捷键）"
        }
    }

    private func installHandlerIfNeeded() {
        guard eventHandlerRef == nil else { return }
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        var handler: EventHandlerRef?
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            quickEntryHotKeyHandler,
            1,
            &eventSpec,
            nil,
            &handler
        )
        if status == noErr {
            eventHandlerRef = handler
        }
    }

    private func unregisterCurrentHotKey() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
    }

    private func saveConfig() {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
