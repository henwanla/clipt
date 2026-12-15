import AppKit
import Carbon.HIToolbox

struct KeyCombo: Equatable, Codable {
    let code: UInt32
    let modifiers: UInt32
    static let standard = KeyCombo(code: UInt32(kVK_ANSI_V), modifiers: UInt32(controlKey))
    private static let mask = UInt32(cmdKey | optionKey | shiftKey | controlKey)
    static var saved: Self {
        guard let data = UserDefaults.standard.data(forKey: "combo"),
              let value = try? JSONDecoder().decode(Self.self, from: data), value.validationError == nil else { return .standard }
        return value
    }

    // Carbon virtual key codes, not characters: a Chinese IME must not change the shortcut.
    private static let labels: [UInt32: String] = [
        0:"A",1:"S",2:"D",3:"F",4:"H",5:"G",6:"Z",7:"X",8:"C",9:"V",11:"B",12:"Q",13:"W",14:"E",15:"R",16:"Y",17:"T",
        18:"1",19:"2",20:"3",21:"4",22:"6",23:"5",24:"=",25:"9",26:"7",27:"-",28:"8",29:"0",30:"]",31:"O",
        32:"U",33:"[",34:"I",35:"P",37:"L",38:"J",39:"'",40:"K",41:";",42:"\\",43:",",44:"/",45:"N",46:"M",47:".",
        49:"Space",50:"`",122:"F1",120:"F2",99:"F3",118:"F4",96:"F5",97:"F6",98:"F7",100:"F8",101:"F9",109:"F10",103:"F11",111:"F12"
    ]

    static func recording(_ event: NSEvent) -> Self {
        let flags = event.modifierFlags
        var value: UInt32 = 0
        if flags.contains(.control) { value |= UInt32(controlKey) }
        if flags.contains(.option) { value |= UInt32(optionKey) }
        if flags.contains(.shift) { value |= UInt32(shiftKey) }
        if flags.contains(.command) { value |= UInt32(cmdKey) }
        return Self(code: UInt32(event.keyCode), modifiers: value)
    }

    var title: String {
        var names: [String] = []
        if modifiers & UInt32(controlKey) != 0 { names.append("Ctrl") }
        if modifiers & UInt32(optionKey) != 0 { names.append("⌥") }
        if modifiers & UInt32(shiftKey) != 0 { names.append("⇧") }
        if modifiers & UInt32(cmdKey) != 0 { names.append("⌘") }
        names.append(Self.labels[code] ?? "?")
        return names.joined(separator: " + ")
    }

    var validationError: String? {
        guard Self.labels[code] != nil, modifiers & ~Self.mask == 0 else { return L("请选择字母、数字、标点、空格或 F1–F12。") }
        guard modifiers & UInt32(controlKey | optionKey | cmdKey) != 0 else { return L("请同时按住 Control、Option 或 Command。") }
        if modifiers == UInt32(cmdKey) { return L("单独的 ⌘ 组合保留给原应用，请增加一个修饰键。") }
        return nil
    }

    func matchesSystemKey(code: UInt32, flags: UInt32) -> Bool {
        self.code == code && modifiers == (flags & Self.mask)
    }

    func conflictsWithSystem() -> Bool {
        var array: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&array) == noErr, let rows = array?.takeRetainedValue() as? [[String: Any]] else { return false }
        return rows.contains { row in
            guard (row["kHISymbolicHotKeyEnabled"] as? NSNumber)?.boolValue == true,
                  let code = row["kHISymbolicHotKeyCode"] as? NSNumber,
                  let flags = row["kHISymbolicHotKeyModifiers"] as? NSNumber else { return false }
            return matchesSystemKey(code: code.uint32Value, flags: flags.uint32Value)
        }
    }
}

// Keep the old registration alive until a replacement is known to work.
struct HotKeySlot<Handle> {
    private var held: (KeyCombo, Handle)?
    var current: KeyCombo? { held?.0 }

    mutating func change(to key: KeyCombo, isReserved: (KeyCombo) -> Bool,
                         acquire: (KeyCombo) -> Handle?, release: (Handle) -> Void) -> String? {
        if let message = key.validationError { return message }
        if key == current { return nil }
        if isReserved(key) { return L("%@ 已是系统快捷键，请换一个。", key.title) }
        guard let new = acquire(key) else { return L("%@ 已被占用或不可用，未替换原热键。", key.title) }
        clear(release: release)
        held = (key, new)
        return nil
    }

    mutating func clear(release: (Handle) -> Void) {
        if let old = held { release(old.1) }
        held = nil
    }
}

// No keyboard tap. Only the user's chosen global combination is registered.
final class Shortcut {
    private var slot = HotKeySlot<EventHotKeyRef>()
    private var handler: EventHandlerRef?
    var current: KeyCombo? { slot.current }
    var action: () -> Void = {}

    private func install() -> Bool {
        if handler != nil { return true }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                    nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                  id.signature == 0x434e5354, id.id == 1 else { return OSStatus(eventNotHandledErr) }
            let binding = Unmanaged<Shortcut>.fromOpaque(userData).takeUnretainedValue()
            binding.action()
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
        return status == noErr
    }

    func replace(with value: KeyCombo) -> String? {
        guard install() else { return L("无法启动热键服务，请重试。") }
        return slot.change(to: value, isReserved: { $0.conflictsWithSystem() },
                           acquire: Self.register, release: Self.release)
    }

    private static func release(_ handle: EventHotKeyRef) { UnregisterEventHotKey(handle) }

    private static func register(_ value: KeyCombo) -> EventHotKeyRef? {
        let target = GetApplicationEventTarget()
        // Unlike shared registration, this probe fails if anyone has already registered the key.
        // Release immediately. The lasting registration is shared and can't silence a later owner.
        var probe: EventHotKeyRef?
        guard RegisterEventHotKey(value.code, value.modifiers, EventHotKeyID(signature: 0x434e5354, id: 2),
                                  target, UInt32(kEventHotKeyExclusive), &probe) == noErr, let probe else { return nil }
        guard UnregisterEventHotKey(probe) == noErr else { return nil }
        var newKey: EventHotKeyRef?
        guard RegisterEventHotKey(value.code, value.modifiers, EventHotKeyID(signature: 0x434e5354, id: 1),
                                  target, 0, &newKey) == noErr else { return nil }
        return newKey
    }

    func disable() { slot.clear(release: Self.release) }

    deinit {
        disable()
        if let handler { RemoveEventHandler(handler) }
    }
}
