import Foundation

enum Category: String, CaseIterable {
    case all = "全部", favorites = "收藏", text = "文本", link = "链接", image = "图片", files = "文件"

    var label: String { L(rawValue) }

    var icon: String {
        switch self {
        case .all: return "square.stack"
        case .favorites: return "star.fill"
        case .text: return "text.alignleft"
        case .link: return "link"
        case .image: return "photo"
        case .files: return "folder.fill"
        }
    }
}

enum Payload: Codable, Equatable {
    case text(String)
    case image(bytes: Data, isPNG: Bool, width: Int, height: Int)
    case files([URL])

    // Keep v1 image archives readable, preserving original JPEG bytes without re-encoding.
    static func isJPEG(_ data: Data) -> Bool { data.starts(with: [0xff, 0xd8, 0xff]) }

    var cost: Int {
        switch self {
        case .text(let s): return s.utf8.count
        case .image(let data, _, _, _): return data.count
        case .files(let urls): return urls.reduce(0) { $0 + $1.absoluteString.utf8.count }
        }
    }

    var category: Category {
        switch self {
        case .text(let s):
            // Avoid parsing an entire source file as a URL.
            if s.utf8.count < 8192, s.lowercased().hasPrefix("http"),
               !s.contains(where: { $0.isWhitespace }), let url = URL(string: s),
               ["http", "https"].contains(url.scheme?.lowercased()), !(url.host ?? "").isEmpty { return .link }
            return .text
        case .image: return .image
        case .files: return .files
        }
    }

    var summary: String {
        switch self {
        case .text(let s):
            let line = s.prefix(240).split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            return line.isEmpty ? L("空白字符") : line
        case .image(let bytes, let png, let w, let h): return L("%@ 图片  ·  %d × %d", png ? "PNG" : (Self.isJPEG(bytes) ? "JPEG" : "TIFF"), w, h)
        case .files(let urls):
            let first = urls.first?.lastPathComponent ?? L("文件")
            return urls.count > 1 ? L("%@ 等 %d 个文件", first, urls.count) : first
        }
    }

    var searchText: String {
        switch self {
        case .text(let s): return s
        case .files(let files): return files.map(\.path).joined(separator: "\n")
        case .image: return summary
        }
    }
}

struct Clip: Identifiable, Codable {
    let id: UUID
    let payload: Payload
    var source: String
    var date: Date
    var favorite: Bool

    init(_ payload: Payload, source: String, date: Date = Date()) {
        self.id = UUID()
        self.payload = payload
        self.source = source
        self.date = date
        self.favorite = false
    }

    func matches(_ category: Category, terms: [String]) -> Bool {
        guard category == .all || (category == .favorites ? favorite : payload.category == category) else { return false }
        if terms.isEmpty { return true }
        let body = payload.searchText
        return terms.allSatisfy { term in
            source.localizedCaseInsensitiveContains(term) || body.localizedCaseInsensitiveContains(term)
        }
    }
}

struct Retention: Equatable {
    let limit: Int
    let days: Int
    let budgetMiB: Int
    var byteBudget: Int { budgetMiB * 1024 * 1024 }
    static let standard = Retention(limit: 200, days: 0)!
    init?(limit: Int, days: Int, budgetMiB: Int = 64) {
        guard (1...2000).contains(limit), (0...3650).contains(days), [16, 32, 64].contains(budgetMiB) else { return nil }
        self.limit = limit; self.days = days; self.budgetMiB = budgetMiB
    }
}

struct History {
    var bytes: Int { items.reduce(0) { $0 + $1.payload.cost } }
    static let maxSingle = 16 * 1024 * 1024
    private(set) var items: [Clip]

    init(_ saved: [Clip] = []) {
        items = saved.sorted { $0.date > $1.date }
    }

    // Favorites occupy slots but are never evicted automatically, even if they alone exceed the cap.
    @discardableResult
    mutating func prune(_ rule: Retention, now: Date = Date()) -> Int {
        let before = items.count
        let cutoff = now.addingTimeInterval(-Double(rule.days) * 86400)
        let favorites = items.lazy.filter(\.favorite)
        var slots = max(0, rule.limit - favorites.count)
        var remaining = rule.byteBudget - favorites.reduce(0) { $0 + $1.payload.cost }
        items = items.filter { clip in
            if clip.favorite { return true }
            guard slots > 0, rule.days == 0 || clip.date > cutoff else { return false }
            // Evict the oldest non-favorites first, just as record() does.
            if clip.payload.cost > remaining { slots = 0; return false }
            remaining -= clip.payload.cost
            slots -= 1
            return true
        }
        return before - items.count
    }

    // A repeat keeps the same id and favorite status, including when clicked in the panel.
    @discardableResult
    mutating func record(_ payload: Payload, from source: String, now: Date = Date(), rule: Retention = .standard) -> Bool {
        let bytes = payload.cost
        guard bytes > 0, bytes <= Self.maxSingle else { return false }
        var next = items
        if let index = next.firstIndex(where: { $0.payload == payload }) {
            var entry = next.remove(at: index)
            entry.date = now
            entry.source = source
            next.insert(entry, at: 0)
        } else {
            var total = next.reduce(bytes) { $0 + $1.payload.cost }
            while next.count >= rule.limit || total > rule.byteBudget {
                guard let i = next.lastIndex(where: { !$0.favorite }) else { return false }
                total -= next.remove(at: i).payload.cost
            }
            next.insert(Clip(payload, source: source, date: now), at: 0)
        }
        items = next
        return true
    }

    mutating func toggleFavorite(_ id: UUID) {
        if let i = items.firstIndex(where: { $0.id == id }) { items[i].favorite.toggle() }
    }

    mutating func delete(_ id: UUID) { items.removeAll { $0.id == id } }
    mutating func clear(keepFavorites: Bool) { items.removeAll { !keepFavorites || !$0.favorite } }

    func results(category: Category, query: String) -> [Clip] {
        let terms = query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        return items.filter { $0.matches(category, terms: terms) }
    }
}

enum Privacy {
    private static let ignored: Set<String> = [
        "org.nspasteboard.TransientType", "org.nspasteboard.ConcealedType",
        "org.nspasteboard.AutoGeneratedType", "com.agilebits.onepassword",
        "com.typeit4me.clipping", "de.petermaurer.TransientPasteboardType",
        "Pasteboard generator type", "com.apple.is-remote-clipboard-private",
        "com.apple.pasteboard.promised-file-url"
    ]
    private static let managers = ["com.agilebits.", "com.1password.", "com.bitwarden.",
                                   "com.apple.Passwords", "org.keepassxc.", "com.dashlane.", "com.lastpass."]
    static func shouldSkip(types: Set<String>, bundle: String) -> Bool {
        !types.isDisjoint(with: ignored) || managers.contains { bundle.lowercased().hasPrefix($0.lowercased()) }
    }
}

extension Privacy {
    // These are best-effort hints, not a guarantee. Never log the input or matched ranges.
    private static let patterns = [
        #"-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----"#,
        #"\b(?:github_pat_[A-Za-z0-9_]{20,}|gh[pousr]_[A-Za-z0-9]{20,}|sk-(?:proj-)?[A-Za-z0-9_-]{20,}|AKIA[A-Z0-9]{16})\b"#,
        #"(?i)\bbearer[ \t]+[A-Za-z0-9_=.+/~-]{12,}"#,
        #"(?i)(?:\b(?:password|passwd|access[_-]?token|api[_-]?key|client[_-]?secret|secret[_-]?key)\b|密码|密碼|密钥)[\"'\s]{0,8}[:=：][\s\"']{0,8}[^\s,;\"']{3,}"#,
        #"(?i)(?:验证码|驗證碼|認証コード|verification code|one.time code|\botp\b)[^0-9\r\n]{0,18}[0-9]{4,8}\b"#
    ].map { try! NSRegularExpression(pattern: $0) }

    static func sensitive(_ text: String) -> Bool {
        let range = NSRange(text.startIndex..., in: text)
        return patterns.contains { $0.firstMatch(in: text, range: range) != nil }
    }

    static func excluded(_ bundle: String, by list: [String: String]) -> Bool {
        !bundle.isEmpty && (list[bundle.lowercased()] != nil || shouldSkip(types: [], bundle: bundle))
    }
}
