import Foundation
import CryptoKit
import Carbon.HIToolbox

// No NSApplication, pasteboard, keychain, real hotkey registration or simulated input here.
@main struct Checks {
    private static var total = 0
    private static func check(_ passed: Bool, _ why: String, line: Int = #line) {
        guard passed else { fatalError("Line \(line): \(why)") }
        total += 1
    }

    static func main() throws {
        try accessAndImages()
        try shortcuts()
        retention()
        records()
        privacy()
        check(Payload.text("  hi\n\tthere").plainText == "  hi\n\tthere", "plain text spacing")
        check(Payload.files([URL(fileURLWithPath: "/tmp/a b"), URL(fileURLWithPath: "/tmp/二")]).plainText == "/tmp/a b\n/tmp/二", "multifile paths")
        check(Payload.unformat(Data(#"{\rtf1\ansi{\b Plain} text}"#.utf8)) == "Plain text", "remove RTF styling")
        check((try? LocalOCR.extract(Data([0,1,2]))) == nil, "invalid image rejected")
        if CommandLine.arguments.contains("--vision") {
            let data = try Data(contentsOf: URL(fileURLWithPath: "Tests/ocr.png"))
            check(try LocalOCR.extract(data).text.uppercased().contains("CLIPT"), "recognize synthetic text locally")
            let mixed = try Data(contentsOf: URL(fileURLWithPath: "Tests/ocr-mixed.png"))
            let output = try LocalOCR.extract(mixed)
            if !output.fast {
                let cjk = try LocalOCR.extract(mixed, language: .simplified).text
                check(cjk.contains("文字") && cjk.contains("2026"), "recognize Chinese and English together")
                print("Mixed Chinese and English Vision fixture OK")
            } else { print("Fast-only Vision environment: mixed-language accuracy not asserted") }
            print("Local Vision fixture OK")
        }
        try storage()
        print("OK: \(total) checks passed (offline)")
    }

    static func accessAndImages() throws {
        check(LaunchPlan(alreadyExplained: false, persist: true, justConfirmed: false).step == .welcome, "upgrade must not open old Keychain before explanation")
        check(LaunchPlan(alreadyExplained: true, persist: false, justConfirmed: true).step == .session, "no vault for memory-only")
        check(LaunchPlan(alreadyExplained: true, persist: true, justConfirmed: false).step == .silentUnlock, "only silent access at launch")
        check(LaunchPlan(alreadyExplained: true, persist: true, justConfirmed: true).step == .explainKeychain, "explain before Keychain")
        check(!ClipboardAccess.deny.mayRead(confirmed: true), "never read when denied")
        check(!ClipboardAccess.ask.mayRead(confirmed: false) && !ClipboardAccess.systemDefault.mayRead(confirmed: false), "no unsolicited clipboard prompts")
        check(ClipboardAccess.allow.mayRead(confirmed: false), "authorized access resumes")
        check(try OCRLanguage.simplified.codes(supported: ["en-US", "zh-Hans"]) == ["zh-Hans", "en-US"], "Chinese prioritized")
        check((try? OCRLanguage.japanese.codes(supported: ["en-US"])) == nil, "unsupported language not silently converted to English")
        let fallback = try LocalOCR.retry(language: .automatic) { $0 == .accurate ? "" : "fallback" }
        check(fallback.fast && fallback.text == "fallback", "empty primary result retries")
        var attempts = 0
        _ = try? LocalOCR.retry(language: .automatic) { _ in attempts += 1; throw CancellationError() }
        check(attempts == 1, "cancel does not start secondary OCR")
        let bytes = try Data(contentsOf: URL(fileURLWithPath: "Tests/ocr-mixed.png"))
        check(ScaledImage.decode(bytes, limit: 80)?.width == 80, "thumbnail downsampling")
        check(Payload.isJPEG(Data([0xff, 0xd8, 0xff, 0xe0])) && !Payload.isJPEG(bytes), "preserve JPEG type")
        let imageFile = URL(fileURLWithPath: "Tests/ocr-mixed.png").standardizedFileURL
        check(Payload.files([imageFile]).imageFile == imageFile, "single image file supports explicit OCR")
        check(Payload.files([imageFile,imageFile]).imageFile == nil && Payload.files([URL(fileURLWithPath: "/tmp/File.txt")]).imageFile == nil, "multi-file and unrelated files not scanned")
        check(try OCRInput.approvedFile(imageFile).bytes() == bytes, "load only the approved fixture")
        var history = History(); let pending = PendingHistory()
        check(pending.submit(history), "first pending write starts writer")
        _ = pending.next()
        for n in 1...10 { history.record(.text(String(n)), from: "Fixture"); _ = pending.submit(history) }
        check(pending.next()?.items.count == 10 && pending.next() == nil, "only newest pending history retained")
        check(pending.submit(history), "writer restarted after flush")
        print("Permission policy, OCR fallback, image bounds and pending write checks OK")
    }

    static func shortcuts() throws {
        let hotkey = KeyCombo.standard
        check(hotkey.code == UInt32(kVK_ANSI_V), "V key")
        check(hotkey.modifiers == UInt32(controlKey), "only control, not command")
        check(hotkey.title == "Ctrl + V", "default title")
        check(hotkey.validationError == nil, "default is accepted")
        let alternate = KeyCombo(code: UInt32(kVK_ANSI_J), modifiers: UInt32(shiftKey | controlKey))
        check(alternate.title == "Ctrl + ⇧ + J", "custom label")
        let saved = try JSONEncoder().encode(alternate)
        check(try JSONDecoder().decode(KeyCombo.self, from: saved) == alternate, "custom combo persists")
        check(KeyCombo(code: 9, modifiers: 0).validationError != nil, "no plain letters")
        check(KeyCombo(code: 9, modifiers: UInt32(shiftKey)).validationError != nil, "no shifted letters")
        let paste = KeyCombo(code: UInt32(kVK_ANSI_V), modifiers: UInt32(cmdKey))
        check(paste.validationError != nil, "never replace command-v")
        check(!hotkey.matchesSystemKey(code: paste.code, flags: paste.modifiers), "distinguish command and control")
        check(hotkey.matchesSystemKey(code: 9, flags: UInt32(controlKey | alphaLock)), "caps lock is not part of binding")
        var slot = HotKeySlot<Int>()
        var log: [String] = []
        func set(_ combo: KeyCombo, reserved: Bool = false, token: Int? = nil) -> String? {
            slot.change(to: combo, isReserved: { _ in reserved }, acquire: { _ in
                log.append("acquire"); return token
            }, release: { log.append("release \($0)") })
        }
        check(set(hotkey, reserved: true) != nil && slot.current == nil, "conflict at launch leaves no fallback")
        check(set(paste, token: 9) != nil && log.isEmpty, "reject before touching registry")
        check(set(hotkey, token: 1) == nil && slot.current == hotkey, "single registration")
        check(set(hotkey) == nil && log.count == 1, "same combo does not reregister")
        check(set(alternate, reserved: true) != nil && log.count == 1, "system shortcut protected")
        check(set(alternate) != nil && slot.current == hotkey, "busy shortcut preserves old combo")
        check(set(alternate, token: 2) == nil && slot.current == alternate, "custom combo becomes active")
        check(log == ["acquire", "acquire", "acquire", "release 1"], "acquire before release")
        check(set(.standard, token: 3) == nil && log.last == "release 2", "restore default")
        slot.clear { log.append("release \($0)") }
        check(slot.current == nil && log.last == "release 3", "disable removes registration")
        print("Hotkeys: defaults, guardrails, conflict rollback, disable and reset OK")
    }

    static func retention() {
        let now = Date(timeIntervalSince1970: 2_000_000)
        var h = History()
        for age in [10, 5, 2, 1, 0] {
            h.record(.text(String(age)), from: "Test", now: now.addingTimeInterval(-Double(age)*86400))
        }
        h.toggleFavorite(h.items.last!.id)
        check(h.prune(.standard, now: now) == 0, "default has no time limit")
        check(h.prune(Retention(limit: 6, days: 2)!, now: now) == 2, "expiry including boundary")
        check(h.items.last?.favorite == true, "old favorite survives")
        check(h.prune(Retention(limit: 2, days: 0)!, now: now) == 1, "shrink count")
        check(h.items.map(\.payload) == [.text("0"),.text("10")], "newest plus favorite retained")
        check(Retention(limit: 0, days: 35) == nil && Retention(limit: 3, days: -1) == nil, "invalid settings")
        let tiny = Retention(limit: 1, days: 0)!
        h.prune(tiny, now: now)
        check(!h.record(.text("overflow"), from: "test", rule: tiny), "favorite fills custom cap")
    }

    static func records() {
        var h = History()
        let code = Payload.text("  SELECT  订单号\n FROM order_line;\n")
        check(h.record(code, from: "Editor"), "first insert")
        let first = h.items[0].id
        h.toggleFavorite(first)
        h.record(.text("https://example.org/a"), from: "Browser")
        h.record(.text("https://example.org/a with extra text"), from: "Browser")
        h.record(.files([URL(fileURLWithPath: "/tmp/合同.pdf"), URL(fileURLWithPath: "/tmp/附件.csv")]), from: "Finder")
        h.record(.image(bytes: Data([1, 2, 3]), isPNG: true, width: 240, height: 360), from: "Camera")
        h.record(code, from: "IDE")
        check(h.items.count == 5 && h.items.first?.id == first, "repeat moves to top without duplication")
        check(h.items.first?.favorite == true && h.items.first?.source == "IDE", "keep favorite and update source")
        check(h.items.first?.payload == code, "preserve whitespace")
        check(h.results(category: .text, query: "select ide 订单").count == 1, "case-insensitive multiword search")
        check(h.results(category: .link, query: "").count == 1, "classify an actual URL")
        check(h.results(category: .text, query: "").count == 2, "don't classify a sentence as URL")
        check(h.results(category: .files, query: "附件").first?.payload.summary == "合同.pdf 等 2 个文件", "search all files")
        check(h.results(category: .image, query: "PNG").count == 1, "image category")
        check(h.results(category: .favorites, query: "order_line").count == 1, "search favorites")
        h.clear(keepFavorites: true)
        check(h.items.count == 1 && h.items.first?.id == first, "keep favorites on clear")
        for i in 1...220 { h.record(.text("row \(i)"), from: "Fixture") }
        check(h.items.count == 200 && h.items.last?.id == first, "count cap protects favorites")
        for item in h.items where !item.favorite { h.toggleFavorite(item.id) }
        check(!h.record(.text("overflow"), from: "Fixture") && h.items.count == 200, "never evict favorites")
        h.delete(first)
        check(!h.items.contains { $0.id == first }, "individual delete")
        h.clear(keepFavorites: false)
        check(h.items.isEmpty, "full clear")
        let data = Data(repeating: 7, count: History.maxSingle)
        for i in 1...5 { h.record(.image(bytes: data, isPNG: true, width: i, height: 3), from: "Fixture") }
        check(h.items.count == 4, "total bytes cap")
        let budget = Retention(limit: 200, days: 0, budgetMiB: 16)!
        h.toggleFavorite(h.items.last!.id)
        check(h.prune(budget) == 3 && h.bytes == budget.byteBudget && h.items[0].favorite, "capacity preview protects favorites")
        check(!h.record(.text("full"), from: "Fixture", rule: budget), "favorite fills byte budget")
        check(Retention(limit: 1, days: 0, budgetMiB: 0) == nil, "invalid capacity")
        check(!h.record(.image(bytes: data + Data([1]), isPNG: true, width: 1, height: 1), from: "Fixture"), "single entry cap")
        print("History: text, links, images, files, search, favorites, eviction OK")
    }

    static func privacy() {
        for type in ["ConcealedType", "TransientType", "AutoGeneratedType"] {
            check(Privacy.shouldSkip(types: ["public.utf8-plain-text", "org.nspasteboard." + type], bundle: "test"), "skip \(type)")
        }
        check(Privacy.shouldSkip(types: [], bundle: "com.apple.Passwords"), "password manager exclusion")
        check(!Privacy.shouldSkip(types: ["public.png"], bundle: "test.editor"), "ordinary data")
        check(Privacy.excluded("COM.EXAMPLE.EDITOR", by: ["com.example.editor": "Demo"]), "case-insensitive app ID")
        check(!Privacy.excluded("com.example.editor.pro", by: ["com.example.editor": "Demo"]), "different app")
        check(Privacy.sensitive("验证码：314159"), "labeled code")
        check(Privacy.sensitive("password = example-only"), "labeled password")
        check(Privacy.sensitive("Authorization: Bearer " + String(repeating: "a", count: 22)), "auth marker")
        check(!Privacy.sensitive("order: 314159"), "normal numbers")
        check(!Privacy.sensitive("Password reset help"), "ordinary text")
        print("Privacy markers, exclusions and text rules OK")
    }

    static func storage() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ClipNestTests-\(UUID().uuidString)")
        let key = SymmetricKey(size: .bits256)
        let vault = try Vault(directory: folder, key: key)
        defer { try? FileManager.default.removeItem(at: folder) }
        let archive = Archive()
        var history = try archive.start(vault)
        let sentinel = "test-secret-abcd-0123456789"
        history.record(.text(sentinel), from: "Editor", now: Date(timeIntervalSince1970: 1000))
        let id = history.items[0].id
        history.record(.files([URL(fileURLWithPath: "/tmp/note.txt")]), from: "Finder", now: Date(timeIntervalSince1970: 1001))
        history.record(.image(bytes: Data([1,2]), isPNG: false, width: 2, height: 3), from: "Fixture", now: Date(timeIntervalSince1970: 1002))
        try archive.sync(history)
        let path = folder.appendingPathComponent(id.uuidString + ".clip")
        let encrypted = try Data(contentsOf: path)
        check(encrypted.range(of: Data(sentinel.utf8)) == nil, "no cleartext on disk")
        try archive.sync(history)
        check(try Data(contentsOf: path) == encrypted, "no rewrite for unchanged item")
        history.toggleFavorite(id)
        try archive.sync(history)
        let second = Archive()
        let restored = try second.start(vault)
        check(archive.diskBytes == second.diskBytes && archive.diskBytes > history.bytes, "encrypted bytes reflect actual file sizes")
        check(restored.items.map(\.payload) == history.items.map(\.payload), "restore original payloads in order")
        check(restored.items.last?.favorite == true, "favorite survives relaunch")
        let badKeyVault = try Vault(directory: folder, key: SymmetricKey(size: .bits256))
        check((try? badKeyVault.load()) == nil, "wrong key rejected")
        var damaged = encrypted
        damaged[damaged.count - 1] ^= 0x01
        try damaged.write(to: path)
        check((try? vault.load()) == nil, "tampering detected")
        history.clear(keepFavorites: false)
        try archive.sync(history)
        check(archive.diskBytes == 0, "clearing history resets disk bytes")
        check(try vault.load().isEmpty, "clear removes encrypted records")
        print("Encrypted archive: round trip, integrity, deletion OK")
    }
}
