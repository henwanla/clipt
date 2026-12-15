// Run only with explicit permission for a visible, temporary UI test. All
// clipboard operations target a named pasteboard, never the system clipboard.
import AppKit
import Carbon.HIToolbox

@main @MainActor struct PanelSmoke {
    enum Problem: Error { case failed(String) }
    static func check(_ ok: Bool, _ why: String) throws {
        guard ok else { throw Problem.failed(why) }
        print("OK: \(why)")
    }
    static func tick(_ ms: Int = 230) async throws { try await Task.sleep(for: .milliseconds(ms)) }
    static func capture(_ panel: Palette, _ label: String) throws {
        guard let view = panel.contentView, panel.isVisible else { throw Problem.failed("panel not visible: \(label)") }
        view.layoutSubtreeIfNeeded(); view.displayIfNeeded()
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { throw Problem.failed("render") }
        view.cacheDisplay(in: view.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: ".build/smoke-\(label).png"))
    }
    // Send only to this test process, using the test panel's local coordinates.
    static func click(_ panel: Palette, x: CGFloat, fromTop: CGFloat) {
        let point = NSPoint(x: x, y: panel.frame.height - fromTop)
        func event(_ type: NSEvent.EventType) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                               timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                               context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
        }
        NSApp.postEvent(event(.leftMouseUp), atStart: true)
        panel.sendEvent(event(.leftMouseDown))
    }
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        guard let domain = Bundle.main.bundleIdentifier, domain == "local.clipnest.uitest" else { exit(2) }
        let prefs = UserDefaults.standard
        prefs.removePersistentDomain(forName: domain)
        prefs.set(true, forKey: "hotkeyOff")
        let board = NSPasteboard.withUniqueName()
        var accesses = 0, mode = ClipboardAccess.ask
        let model = Library(pasteboard: { accesses += 1; return board }, policy: { _ in mode })
        let delegate = AppDelegate(model: model)
        app.delegate = delegate
        Task { @MainActor in
            var result: Int32 = 0
            do {
                try await tick(550)
                guard let panel = delegate.panel else { throw Problem.failed("no panel") }
                try check(model.page == .welcome && !model.isReady && !model.wantsPersistence && accesses == 0, "first launch: no pasteboard access, memory default")
                for (language, start) in [(AppLanguage.simplified,"开始记录"),(.english,"Start recording"),(.japanese,"記録を開始"),(.traditional,"開始記錄")] {
                    model.language = language; try await tick()
                    try check(L("开始记录") == start && AppLanguage.saved == language, "live language \(language.rawValue)")
                    try capture(panel, "welcome-\(language.rawValue)")
                }
                model.language = .simplified
                model.wantsPersistence = true; model.consent(); try await tick()
                try check(model.page == .permission(.keychain) && !model.isReady && accesses == 0, "Keychain explanation before access")
                try capture(panel,"keychain")
                model.cancelPermission(.keychain); try await tick()
                try check(model.isReady && !model.encrypted && !model.wantsPaste && model.count == 0, "session without Keychain or auto-paste")
                board.clearContents(); board.setString("Test 001", forType: .string); model.poll()
                try check(model.count == 1 && model.accessPaused, "Ask: single copy, then pause")
                board.clearContents(); board.setString("Not collected", forType: .string); model.poll()
                try check(model.count == 1, "no second background read")
                model.togglePause(); try await tick(); try capture(panel,"pasteboard")
                try check(model.page == .permission(.clipboard), "explain before resuming")
                mode = .allow; model.confirmPermission(.clipboard)
                model.page = .settings; try await tick(); try capture(panel,"settings")
                model.togglePaste(); try await tick()
                try check(model.page == .permission(.accessibility), "auto-paste explanation before system permission")
                try capture(panel,"accessibility"); model.escape()
                try check(!model.wantsPaste, "cancel keeps copy-only mode")
                model.toggleLogin(); try await tick(); try capture(panel,"login")
                try check(model.page == .permission(.login), "login explanation before registration")
                model.escape(); model.language = .english; try await tick(); try capture(panel,"settings-en")
                model.language = .simplified; model.escape()
                let fixture = try Data(contentsOf: URL(fileURLWithPath: "Tests/ocr-mixed.png"))
                board.clearContents(); board.setData(fixture, forType: .png); board.setString("https://example.org/fixture", forType: .string)
                model.poll(); try await tick(480)
                try check(model.count == 2 && model.results.first?.payload.category == .image, "image plus URL remains an image")
                try capture(panel,"history")
                try check(await Thumbnails.shared.bytes > 0, "list decoded a small thumbnail")
                model.ocrLanguage = .simplified
                // Local key routing only. Never post events to the system or other apps.
                let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .shift, timestamp: 0,
                                             windowNumber: panel.windowNumber, context: nil, characters: "\r",
                                             charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: UInt16(kVK_Return))!
                if panel.isKeyWindow {
                    model.selection = model.results.first!.id
                    panel.sendEvent(event)
                    try check(model.page == .ocr, "panel Shift-Return starts OCR")
                } else {
                    print("Non-key window: testing the image row button instead of sending keyboard input")
                    click(panel, x: 472, fromTop: 134); try await tick(450)
                    try check(model.page == .ocr, "image row button starts OCR")
                }
                for _ in 0..<300 where model.recognizing { try await tick(100) }
                try await tick(); try capture(panel,"ocr")
                try check(model.ocrText.contains("文字") && model.ocrText.contains("2026"), "real mixed-language OCR result in panel")
                try check(model.count == 2 && board.data(forType: .png) == fixture, "OCR preview does not write clipboard or history")
                model.ocrLanguage = .english; model.ocrLanguage = .simplified
                for _ in 0..<300 where model.recognizing { try await tick(100) }
                let output = model.ocrText
                try check(output.contains("文字"), "latest OCR request wins")
                model.sendOCR(copyOnly: true); try await tick(400)
                try check(board.string(forType: .string) == output && !model.presented && model.results.isEmpty, "copy result and release hidden list")
                try check(await Thumbnails.shared.bytes == 0 && model.ocrText.isEmpty, "close clears thumbnails and OCR text")
                model.shortcut.action(); try await tick(320)
                try check(model.results.count == 2 && model.page == .list, "history survives panel reopen")
                for _ in 0..<65 { _ = await Thumbnails.shared.image(id: UUID(), data: fixture, small: true) }
                try check(await Thumbnails.shared.bytes <= Thumbnails.limit, "thumbnail cache stays bounded")
                await Thumbnails.shared.clear()
                try check(await Thumbnails.shared.bytes == 0 && model.count == 2, "free cache preserves history")
                let path = URL(fileURLWithPath: "Tests/ocr-mixed.png").standardizedFileURL
                try check(Board.write(.files([path]), to: board), "test board contains a Finder-style file reference")
                model.poll()
                guard let file = model.results.first, file.payload.imageFile == path else { throw Problem.failed("file reference lost") }
                model.recognize(file); try await tick()
                try check(model.page == .permission(.imageFile(file.id)) && !model.recognizing, "no OCR before file access confirmation")
                try capture(panel, "image-file")
                model.escape(); try check(model.page == .list && model.ocrText.isEmpty, "cancel file read")
                model.recognize(file); model.confirmPermission(.imageFile(file.id))
                for _ in 0..<300 where model.recognizing { try await tick(100) }
                try check(model.ocrText.contains("文字") && model.count == 3, "file OCR reads the approved fixture only")
                model.escape(); model.escape(); model.page = .settings; try await tick()
                try check(model.payloadBytes == fixture.count + path.absoluteString.utf8.count + 8, "history usage counts references, not source file bytes")
                let size = model.payloadBytes
                model.applyRetention(Retention(limit: 200, days: 0, budgetMiB: 16)!, expected: 0)
                try check(model.payloadBytes == size && model.retention.budgetMiB == 16, "reduce capacity without deleting records")
                model.onClose()
                try check(Board.access(board) != .deny, "read AppKit policy for the isolated pasteboard")
            } catch { fputs("FAILED: \(error)\n",stderr); result = 1 }
            model.stop(); board.releaseGlobally(); prefs.removePersistentDomain(forName: domain)
            withExtendedLifetime(delegate) { exit(result) }
        }
        withExtendedLifetime(delegate) { app.run() }
    }
}
