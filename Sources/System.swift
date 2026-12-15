import AppKit
import ApplicationServices
import Carbon.HIToolbox
import ImageIO

enum Board {
    // Reading the policy does not inspect the clipboard contents. Build with
    // both the macOS 15.2 command-line SDK and newer SDKs (15.4+ API).
    static func access(_ board: NSPasteboard) -> ClipboardAccess {
        guard #available(macOS 15.4, *) else { return .allow }
        let key = "accessBehavior"
        guard board.responds(to: NSSelectorFromString(key)), let value = board.value(forKey: key) as? NSNumber,
              let mode = ClipboardAccess(rawValue: value.intValue) else { return .ask }
        // Pre-Tahoe systems allow default access without a prompt.
        if #unavailable(macOS 26), mode == .systemDefault { return .allow }
        return mode
    }

    enum Read { case skip, tooLarge, unreadable, value(Payload) }
    static func read(_ board: NSPasteboard, bundle: String) -> Read {
        guard let items = board.pasteboardItems, !items.isEmpty else { return .skip }
        let types = Set(items.flatMap { $0.types.map(\.rawValue) })
        guard !Privacy.shouldSkip(types: types, bundle: bundle) else { return .skip }
        if types.contains(NSPasteboard.PasteboardType.fileURL.rawValue) {
            let urls = items.compactMap { item -> URL? in
                guard let s = item.string(forType: .fileURL), let url = URL(string: s), url.isFileURL else { return nil }
                return url
            }
            guard urls.count == items.count else { return .unreadable }
            return .value(.files(urls))
        }
        // An image copied from a browser may also advertise its source URL.
        // Preserve actual text selections, but do not turn such images into links.
        let text = board.string(forType: .string)
        let jpeg = NSPasteboard.PasteboardType("public.jpeg")
        let images: [NSPasteboard.PasteboardType] = [.png, jpeg, .tiff]
        let hasImage = images.contains { types.contains($0.rawValue) }
        if let value = text, !value.isEmpty, !(hasImage && Payload.text(value).category == .link) {
            return value.utf8.count <= History.maxSingle ? .value(.text(value)) : .tooLarge
        }
        if !hasImage, types.contains(NSPasteboard.PasteboardType.rtf.rawValue), let rtf = board.data(forType: .rtf),
           let text = Payload.unformat(rtf) { return .value(.text(text)) }
        var oversized = false
        for type in images where types.contains(type.rawValue) {
            guard let data = board.data(forType: type) else { continue }
            if data.count > History.maxSingle { oversized = true; continue }
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let w = properties[kCGImagePropertyPixelWidth] as? Int,
                  let h = properties[kCGImagePropertyPixelHeight] as? Int, w > 0, h > 0 else { continue }
            return .value(.image(bytes: data, isPNG: type == .png, width: w, height: h))
        }
        if oversized { return .tooLarge }
        if let text, !text.isEmpty, text.utf8.count <= History.maxSingle { return .value(.text(text)) }
        if let url = board.string(forType: .URL), !url.isEmpty { return .value(.text(url)) }
        return .skip
    }

    static func write(_ value: Payload, to board: NSPasteboard) -> Bool {
        switch value {
        case .text(let s):
            board.clearContents()
            return board.setString(s, forType: .string)
        case .image(let bytes, let png, _, _):
            board.clearContents()
            let type: NSPasteboard.PasteboardType = png ? .png : (Payload.isJPEG(bytes) ? .init("public.jpeg") : .tiff)
            return board.setData(bytes, forType: type)
        case .files(let urls):
            guard !urls.isEmpty, urls.allSatisfy(\.isFileURL) else { return false }
            board.clearContents()
            return board.writeObjects(urls.map { $0 as NSURL })
        }
    }
}

enum AutoPaste {
    static var permitted: Bool { AXIsProcessTrusted() }

    static func askPermission() {
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
    }

    // The target stays active underneath a nonactivating panel. Never reactivate another app
    // or paste after a focus change, another copy, or an immediate re-open of the panel.
    static func send(to target: NSRunningApplication, whileValid: @escaping () -> Bool,
                     failed: @escaping () -> Void, attempts: Int = 24) {
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(35)) {
            guard whileValid(), !target.isTerminated,
                  NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processIdentifier,
                  permitted else { failed(); return }
            let held = CGEventSource.flagsState(.combinedSessionState)
            if !held.intersection([.maskShift, .maskControl, .maskAlternate, .maskCommand]).isEmpty {
                guard attempts > 0 else { failed(); return }
                send(to: target, whileValid: whileValid, failed: failed, attempts: attempts - 1)
                return
            }
            let key = CGKeyCode(kVK_ANSI_V)
            guard let source = CGEventSource(stateID: .combinedSessionState),
                  let down = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true),
                  let up = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false) else { failed(); return }
            down.flags = .maskCommand
            up.flags = .maskCommand
            down.postToPid(target.processIdentifier)
            up.postToPid(target.processIdentifier)
        }
    }
}
