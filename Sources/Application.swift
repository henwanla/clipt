import AppKit
import Carbon.HIToolbox
import SwiftUI

final class Palette: NSPanel {
    private let library: Library
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(_ library: Library) {
        self.library = library
        let bounds = NSRect(origin: .zero, size: RootPanel.size)
        super.init(contentRect: bounds, styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: false)
        title = L("拾贴")
        isFloatingPanel = true
        level = .floating
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        isMovableByWindowBackground = true
        collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary, .ignoresCycle]
        animationBehavior = .none
        let host = NSHostingView(rootView: RootPanel(model: library))
        host.frame = bounds
        contentView = host
        setAccessibilityLabel(L("拾贴剪贴板历史"))
    }

    func position(centered: Bool) {
        let point = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? .main else { return }
        let space = screen.visibleFrame.insetBy(dx: 10, dy: 10)
        let size = frame.size
        let x = centered ? space.midX - size.width / 2 : point.x - 64
        let below = point.y - size.height - 12
        let above = point.y + 12
        let y = centered ? space.midY - size.height / 2 : (below < space.minY && above + size.height <= space.maxY ? above : below)
        setFrameOrigin(NSPoint(x: max(space.minX, min(x, space.maxX - size.width)),
                               y: max(space.minY, min(y, space.maxY - size.height))))
    }

    // Only the key panel receives these actions. In particular they are NOT global shortcuts.
    private func route(_ event: NSEvent) -> Bool {
        guard isKeyWindow, event.type == .keyDown else { return false }
        let code = Int(event.keyCode)
        let mods = event.modifierFlags.intersection([.option, .command, .control, .shift])
        let editor = firstResponder as? NSTextView
        if editor?.hasMarkedText() == true { return false } // Let the IME handle arrows, return, escape.
        if library.recording {
            if code == kVK_Escape { library.recording = false }
            else if !event.isARepeat { library.setShortcut(.recording(event)) }
            return true
        }
        if code == kVK_Escape && mods.isEmpty { library.escape(); return true }
        if mods == .command && code == kVK_ANSI_Comma && library.isReady {
            library.page = .settings
            return true
        }
        if library.page == .ocr {
            if (code == kVK_Return || code == kVK_ANSI_KeypadEnter) && (mods.isEmpty || mods == .option) {
                if !event.isARepeat { library.sendOCR(copyOnly: mods == .option) }; return true
            }
            return false
        }
        guard library.page == .list || library.page == .detail else { return false }
        if (code == kVK_Return || code == kVK_ANSI_KeypadEnter) && mods == .shift {
            if !event.isARepeat, let item = library.selected { library.plain(item) }; return true
        }
        if mods == .command {
            if library.page == .list, let editor {
                switch code {
                case kVK_ANSI_V: editor.pasteAsPlainText(nil); return true
                case kVK_ANSI_A: editor.selectAll(nil); return true
                case kVK_ANSI_X: editor.cut(nil); return true
                case kVK_ANSI_C where editor.selectedRange().length > 0: editor.copy(nil); return true
                case kVK_ANSI_Z: editor.undoManager?.undo(); return true
                default: break
                }
            }
            switch code {
            case kVK_ANSI_C:
                if let editor, editor.selectedRange().length > 0 { editor.copy(nil) }
                else { library.use(library.selected, copyOnly: true) }
                return true
            case kVK_ANSI_P:
                if let item = library.selected { library.favorite(item) }; return true
            case kVK_ANSI_Y:
                if library.page == .detail { library.escape() }
                else if let item = library.selected { library.detail(item) }; return true
            case kVK_Delete:
                if !event.isARepeat, let item = library.selected { library.remove(item) }; return true
            default: break
            }
            let digits = [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9]
            if library.page == .list, let i = digits.firstIndex(of: code), library.results.indices.contains(i) {
                library.use(library.results[i]); return true
            }
        }
        if (code == kVK_Return || code == kVK_ANSI_KeypadEnter) && (mods.isEmpty || mods == .option) {
            if !event.isARepeat { library.use(library.selected, copyOnly: mods == .option) }; return true
        }
        guard library.page == .list else { return false }
        if code == kVK_Tab && (mods.isEmpty || mods == .shift) {
            library.changeCategory(by: mods.isEmpty ? 1 : -1); return true
        }
        if mods.isEmpty {
            switch code {
            case kVK_UpArrow: library.move(by: -1); return true
            case kVK_DownArrow: library.move(by: 1); return true
            default: break
            }
        }
        return false
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        route(event) || super.performKeyEquivalent(with: event)
    }
    override func sendEvent(_ event: NSEvent) {
        if !route(event) { super.sendEvent(event) }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let model: Library
    init(model: Library = Library()) { self.model = model; super.init() }
    private var status: NSStatusItem!
    private(set) var panel: Palette!
    private var previous: NSRunningApplication?
    private var generation = 0
    private var flashID = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.target = self
        status.button?.action = #selector(menuClick)
        status.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        panel = Palette(model)
        panel.delegate = self
        model.onNeedsAttention = { [weak self] in self?.show() }
        model.onClose = { [weak self] in self?.hide() }
        model.onStatus = { [weak self] in self?.updateStatus() }
        model.onChoose = { [weak self] paste, count in self?.deliver(paste, count: count) }
        model.shortcut.action = { [weak self] in
            guard let self else { return }
            if self.model.recording { self.model.recording = false }
            else { self.toggle() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(frontAppChanged),
                                                          name: NSWorkspace.didActivateApplicationNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(sessionInactive),
                                                          name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(sessionInactive),
                                                          name: NSWorkspace.screensDidSleepNotification, object: nil)
        Updates.shared.start()
        model.start()
        updateStatus()
        if !model.accepted || (model.shortcutEnabled && !model.shortcutReady) { show(settings: model.accepted) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if panel != nil { show() }; return true
    }

    @objc private func sessionInactive(_ note: Notification) {
        generation &+= 1
        hide()
    }

    @objc private func frontAppChanged(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        model.foregroundChanged(to: app.bundleIdentifier ?? "")
        generation += 1
        if panel.isVisible && app.processIdentifier != previous?.processIdentifier { hide() }
    }

    private func updateStatus() {
        panel.title = L("拾贴")
        panel.setAccessibilityLabel(L("拾贴剪贴板历史"))
        let symbol = model.recordingPaused ? "pause.circle" : "doc.on.clipboard"
        let icon = NSImage(systemSymbolName: symbol, accessibilityDescription: L("拾贴"))
        icon?.isTemplate = true
        status.button?.image = icon
        status.button?.toolTip = L("拾贴 · %@\n左键查看历史，右键打开菜单", model.shortcutName)
    }

    private func flash(_ text: String) {
        flashID += 1
        let ticket = flashID
        status.button?.title = " " + text
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            guard self?.flashID == ticket else { return }
            self?.status.button?.title = ""
        }
    }

    @MainActor @objc private func menuClick() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            hide()
            let menu = NSMenu()
            func item(_ title: String, _ action: Selector) {
                let m = NSMenuItem(title: title, action: action, keyEquivalent: "")
                m.target = self; menu.addItem(m)
            }
            item(L("打开拾贴    %@", model.shortcutName), #selector(openHistory))
            if model.isReady {
                item(model.recordingPaused ? L("继续记录") : L("暂停记录"), #selector(pause))
                item(L("设置…"), #selector(preferences))
            }
            if Updates.shared.available { item(L("检查更新…"), #selector(checkUpdates)) }
            menu.addItem(.separator())
            item(L("退出拾贴"), #selector(quit))
            if let button = status.button { menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.minY), in: button) }
        } else { toggle() }
    }

    @objc private func openHistory() { show() }
    @objc private func preferences() { show(settings: true) }
    @objc private func pause() { model.togglePause() }
    @MainActor @objc private func checkUpdates() { Updates.shared.check() }
    @objc private func quit() { NSApp.terminate(nil) }
    private func toggle() { if panel.isVisible { hide() } else { show() } }

    private func show(settings: Bool = false) {
        generation += 1
        let front = NSWorkspace.shared.frontmostApplication
        previous = front?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : front
        model.open(settings: settings)
        panel.position(centered: !model.accepted || settings)
        panel.makeKeyAndOrderFront(nil)
        model.focusSearch()
    }

    private func hide() {
        model.close()
        if panel.isVisible { panel.orderOut(nil) }
    }

    func windowDidResignKey(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.panel.isKeyWindow else { return }
            self.hide()
        }
    }

    private func deliver(_ paste: Bool, count: Int) {
        let target = previous, ticket = generation
        hide()
        guard paste, let target else { flash(L("已复制")); return }
        AutoPaste.send(to: target, whileValid: { [weak self] in
            guard let self else { return false }
            return !self.panel.isVisible && self.generation == ticket && self.model.clipboardChange == count
        }, failed: { [weak self] in self?.flash(L("未自动粘贴")) })
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.shortcut.disable()
        model.stop()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
}

#if !CLIPT_UI_TESTS
@main
struct ClipNest {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
#endif
