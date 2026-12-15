import Foundation
import CryptoKit
import Security
import LocalAuthentication

// One atomic, authenticated file per entry. Never write plaintext to a temporary file.
struct Vault {
    enum Failure: Error { case keyUnavailable, unreadable, invalidEntry }
    let directory: URL
    let key: SymmetricKey
    private let fm = FileManager.default

    init(directory: URL, key: SymmetricKey) throws {
        self.directory = directory
        self.key = key
        try fm.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }

    static func open(interactive: Bool) throws -> Vault {
        let fm = FileManager.default
        let support = try fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        var folder = support.appendingPathComponent("ClipNest/History", isDirectory: true)
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: "local.clipnest.history",
                                    kSecAttrAccount as String: "clip-key-v1"]
        var lookup = query
        lookup[kSecReturnData as String] = true
        lookup[kSecMatchLimit as String] = kSecMatchLimitOne
        // A replaced ad hoc build may no longer be trusted by the previous
        // Keychain item. Never ask for a password or create a key at launch.
        if !interactive {
            let context = LAContext()
            context.interactionNotAllowed = true
            lookup[kSecUseAuthenticationContext as String] = context
        }
        var found: CFTypeRef?
        let result = SecItemCopyMatching(lookup as CFDictionary, &found)
        let key: SymmetricKey
        if result == errSecItemNotFound && interactive {
            if fm.fileExists(atPath: folder.path),
               try fm.contentsOfDirectory(atPath: folder.path).contains(where: { $0.hasSuffix(".clip") }) {
                throw Failure.keyUnavailable // Don't replace a missing key underneath existing entries.
            }
            key = SymmetricKey(size: .bits256)
            var add = query
            add[kSecValueData as String] = key.withUnsafeBytes { Data($0) }
            add[kSecAttrLabel as String] = L("拾贴 · 本机历史记录")
            add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            guard SecItemAdd(add as CFDictionary, nil) == errSecSuccess else { throw Failure.keyUnavailable }
        } else if result == errSecSuccess, let data = found as? Data, data.count == 32 {
            key = SymmetricKey(data: data)
        } else { throw Failure.keyUnavailable }
        let vault = try Vault(directory: folder, key: key)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
        return vault
    }

    private func path(_ id: UUID) -> URL { directory.appendingPathComponent(id.uuidString + ".clip") }

    func load(onSize: (UUID, Int) -> Void = { _, _ in }) throws -> [Clip] {
        let urls = try fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey])
            .filter { $0.pathExtension == "clip" }
        var clips: [Clip] = []
        let decoder = PropertyListDecoder()
        for url in urls {
            let info = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey])
            guard info.isRegularFile == true, info.isSymbolicLink != true,
                  (info.fileSize ?? 0) <= History.maxSingle * 3 else { throw Failure.invalidEntry }
            let clip = try autoreleasepool {
                let box = try AES.GCM.SealedBox(combined: Data(contentsOf: url))
                let plain = try AES.GCM.open(box, using: key)
                return try decoder.decode(Clip.self, from: plain)
            }
            guard path(clip.id).lastPathComponent == url.lastPathComponent else { throw Failure.invalidEntry }
            onSize(clip.id, info.fileSize ?? 0)
            clips.append(clip)
        }
        return clips
    }

    func write(_ item: Clip) throws -> Int {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let bytes = try encoder.encode(item)
        guard let encrypted = try AES.GCM.seal(bytes, using: key).combined else { throw Failure.unreadable }
        try encrypted.write(to: path(item.id), options: .atomic)
        return encrypted.count
    }

    func remove(_ id: UUID) throws {
        let file = path(id)
        if fm.fileExists(atPath: file.path) { try fm.removeItem(at: file) }
    }
}

// Only use this object on the app's serial storage queue. A failed operation is retried on next sync.
final class Archive {
    private var vault: Vault?
    private var sizes: [UUID: Int] = [:]
    var diskBytes: Int { sizes.values.reduce(0, +) }
    private var saved = [UUID: Stamp]()
    private struct Stamp: Equatable {
        let date: Date
        let favorite: Bool
        let source: String
        init(_ clip: Clip) { date = clip.date; favorite = clip.favorite; source = clip.source }
    }

    func start(_ vault: Vault) throws -> History {
        var loadedSizes: [UUID: Int] = [:]
        let items = try vault.load { loadedSizes[$0] = $1 }
        sizes = loadedSizes
        saved.removeAll()
        for item in items { saved[item.id] = Stamp(item) }
        self.vault = vault
        return History(items)
    }

    func sync(_ history: History) throws {
        guard let vault else { throw Vault.Failure.keyUnavailable }
        let ids = Set(history.items.map(\.id))
        for id in Set(saved.keys).subtracting(ids) {
            try vault.remove(id)
            saved.removeValue(forKey: id)
            sizes.removeValue(forKey: id)
        }
        for item in history.items where saved[item.id] != Stamp(item) {
            sizes[item.id] = try autoreleasepool { try vault.write(item) }
            saved[item.id] = Stamp(item)
        }
    }
}

// A slow disk must not leave one complete history snapshot queued per copy.
// One writer drains the newest pending snapshot; stop() still flushes the queue.
final class PendingHistory: @unchecked Sendable {
    private let lock = NSLock()
    private var pending: History?
    private var writing = false
    func submit(_ snapshot: History) -> Bool {
        lock.withLock {
            pending = snapshot
            guard !writing else { return false }
            writing = true
            return true
        }
    }
    func next() -> History? {
        lock.withLock {
            guard let newest = pending else { writing = false; return nil }
            pending = nil
            return newest
        }
    }
}
