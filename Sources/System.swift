import AppKit
import ApplicationServices
import Carbon.HIToolbox
import ImageIO

enum Board {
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
        // Favor plain text if a web selection supplies both a rich preview and a string.
        if let value = board.string(forType: .string), !value.isEmpty {
            return value.utf8.count <= History.maxSingle ? .value(.text(value)) : .tooLarge
        }
        if types.contains(NSPasteboard.PasteboardType.rtf.rawValue), let rtf = board.data(forType: .rtf),
           let text = Payload.unformat(rtf) { return .value(.text(text)) }
        for type in [NSPasteboard.PasteboardType.png, .tiff] where types.contains(type.rawValue) {
            guard let data = board.data(forType: type) else { continue }
            if data.count > History.maxSingle { return .tooLarge }
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let w = properties[kCGImagePropertyPixelWidth] as? Int,
                  let h = properties[kCGImagePropertyPixelHeight] as? Int, w > 0, h > 0 else { continue }
            return .value(.image(bytes: data, isPNG: type == .png, width: w, height: h))
        }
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
            return board.setData(bytes, forType: png ? .png : .tiff)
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
