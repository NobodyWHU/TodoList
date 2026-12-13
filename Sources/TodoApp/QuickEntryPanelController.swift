import AppKit
import SwiftUI
import TodoCore

final class FloatingQuickEntryPanel: NSPanel {
    var onEscapePressed: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        onEscapePressed?()
    }
}

@MainActor
public final class QuickEntryPanelController: NSObject, NSWindowDelegate {
    public static let shared = QuickEntryPanelController()

    private var panel: FloatingQuickEntryPanel?
    private var previousApp: NSRunningApplication?
    private var store: TodoStore?
    private var onOpenMainWindow: (() -> Void)?

    private override init() {
        super.init()
    }

    public func configure(store: TodoStore, onOpenMainWindow: @escaping () -> Void) {
        self.store = store
        self.onOpenMainWindow = onOpenMainWindow
    }

    public var isVisible: Bool {
        panel?.isVisible ?? false
    }

    public func toggle() {
        if isVisible {
            dismiss(restorePreviousApp: true)
        } else {
            show()
        }
    }

    public func show() {
        guard let store else { return }

        // Remember previously focused external app so we can return focus seamlessly
        if let front = NSWorkspace.shared.frontmostApplication,
           front.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApp = front
        }

        // Rebuild content each time so state & default target start fresh and focused
        let rootView = QuickEntryPanelView(
            store: store,
            hotKeyManager: GlobalHotKeyManager.shared,
            onDismiss: { [weak self] in
                self?.dismiss(restorePreviousApp: true)
            },
            onOpenMainWindow: { [weak self] in
                self?.dismiss(restorePreviousApp: false)
                self?.onOpenMainWindow?()
            }
        )

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false

        let panelWidth: CGFloat = 580
        let panelHeight: CGFloat = 190

        let targetPanel: FloatingQuickEntryPanel
        if let existing = panel {
            targetPanel = existing
            existing.contentView = hostingView
        } else {
            let p = FloatingQuickEntryPanel(
                contentRect: NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = true
            p.level = .floating
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            p.isMovableByWindowBackground = true
            p.hidesOnDeactivate = false
            p.delegate = self
            p.onEscapePressed = { [weak self] in
                self?.dismiss(restorePreviousApp: true)
            }
            p.contentView = hostingView
            panel = p
            targetPanel = p
        }

        // Size & center horizontally on the screen where the mouse currently is (Spotlight upper-third feel)
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) }) ?? NSScreen.main
        let visibleFrame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let fittedSize = hostingView.fittingSize
        let width = max(panelWidth, fittedSize.width)
        let height = max(148, min(320, fittedSize.height))
        let originX = visibleFrame.midX - width / 2
        let originY = visibleFrame.minY + visibleFrame.height * 0.68 - height / 2

        targetPanel.setFrame(NSRect(x: originX, y: originY, width: width, height: height), display: true)

        NSApp.activate(ignoringOtherApps: true)
        targetPanel.makeKeyAndOrderFront(nil)
    }

    public func dismiss(restorePreviousApp: Bool) {
        panel?.orderOut(nil)
        if restorePreviousApp, let prev = previousApp {
            prev.activate(options: [])
            previousApp = nil
        }
    }

    public func windowDidResignKey(_ notification: Notification) {
        // Click outside dismisses panel smoothly without stealing focus back
        if panel?.isVisible == true {
            panel?.orderOut(nil)
            previousApp = nil
        }
    }
}
