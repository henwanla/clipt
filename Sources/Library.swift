import AppKit
import ServiceManagement
import SwiftUI

enum Page { case welcome, loading, list, detail, ocr, settings, confirmClear }

final class Library: ObservableObject {
    private let prefs = UserDefaults.standard
    private let storage = DispatchQueue(label: "local.clipnest.storage", qos: .utility)
    private let searchQueue = DispatchQueue(label: "local.clipnest.search", qos: .userInitiated)
    private let archive = Archive()
    private var searchTask: DispatchWorkItem?
    private var history = History()
    private var lastChange = 0
    private var timer: Timer?
    private var maintenance: Timer?
    @Published private(set) var retention = Retention(limit: UserDefaults.standard.integer(forKey: "historyLimit"),
                                                     days: UserDefaults.standard.integer(forKey: "historyDays")) ?? .standard

    func previewRemoval(_ rule: Retention) -> Int {
        var preview = history
        return preview.prune(rule)
    }

    func applyRetention(_ rule: Retention, expected: Int) {
        guard previewRemoval(rule) == expected else { updateResults(reset: false); return }
        retention = rule
        prefs.set(rule.limit, forKey: "historyLimit")
        prefs.set(rule.days, forKey: "historyDays")
        enforceRetention()
        notify(L("已更新保留规则"))
    }

    private func enforceRetention() {
        guard active else { return }
        if history.prune(retention) > 0 { saveChange() }
    }
    private var storageReady = false
    private var feedbackID = UUID()
    private var revision = 0
    private var active = false
    private var listening = false
    weak var searchField: NSTextField?
    var onClose: () -> Void = {}
    var onStatus: () -> Void = {}
    let shortcut = Shortcut()
    @Published var shortcutValue = KeyCombo.saved
    @Published var shortcutEnabled = !UserDefaults.standard.bool(forKey: "hotkeyOff")
    @Published var recording = false
    @Published var shortcutError = ""

    func setShortcut(_ value: KeyCombo) {
        recording = false
        if let message = shortcut.replace(with: value) {
            shortcutError = message
            shortcutReady = shortcut.current != nil
            return
        }
        shortcutValue = value
        shortcutEnabled = true
        shortcutReady = true
        shortcutError = ""
        prefs.set(try? JSONEncoder().encode(value), forKey: "combo")
        prefs.set(false, forKey: "hotkeyOff")
        onStatus()
    }

    func disableShortcut() {
        recording = false
        shortcut.disable()
        shortcutEnabled = false
        shortcutReady = false
        shortcutError = ""
        prefs.set(true, forKey: "hotkeyOff")
        onStatus()
    }

    var shortcutName: String {
        if !shortcutEnabled { return L("热键已关闭") }
        return shortcutReady ? shortcutValue.title : L("热键冲突")
    }
    var onChoose: (Bool, Int) -> Void = { _, _ in }

    @Published private(set) var presentation = 0
    @Published var page: Page = .welcome {
        didSet { if oldValue == .ocr && page != .ocr { cancelOCR() } }
    }
    @Published private(set) var recognizing = false
    @Published private(set) var ocrError = ""
    @Published private(set) var ocrText = ""
    private var reading: Task<Void, Never>?
    private var recognitionID = UUID()

    func cancelOCR() {
        reading?.cancel()
        reading = nil
        recognitionID = UUID()
        recognizing = false
        ocrText = ""
        ocrError = ""
    }

    func recognize(_ clip: Clip) {
        guard case .image(let bytes, _, _, _) = clip.payload else { return }
        cancelOCR()
        let token = recognitionID
        selection = clip.id
        page = .ocr
        recognizing = true
        reading = Task.detached(priority: .userInitiated) { [weak self] in
            let output = Result { try LocalOCR.recognize(bytes) }
            guard !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                guard let self, self.page == .ocr, self.recognitionID == token, self.selection == clip.id else { return }
                self.recognizing = false
                switch output {
                case .success(let text): self.ocrText = text
                case .failure(LocalOCR.Failure.empty): self.ocrError = L("未识别到文字")
                case .failure: self.ocrError = L("图片识别失败")
                }
            }
        }
    }

    func sendOCR(copyOnly: Bool = false) {
        guard page == .ocr, !ocrText.isEmpty else { return }
        send(.text(ocrText), copyOnly: copyOnly)
    }

    func plainTitle(_ clip: Clip) -> String {
        switch clip.payload {
        case .files: return pasteEnabled ? L("粘贴文件路径") : L("复制文件路径")
        case .text: return pasteEnabled ? L("纯文本粘贴") : L("复制纯文本")
        case .image: return L("识别文字")
        }
    }

    func plain(_ clip: Clip) {
        guard !searching else { return }
        if let text = clip.payload.plainText { send(.text(text), copyOnly: false) }
        else { recognize(clip) }
    }
    @Published var query = "" { didSet { if query != oldValue { updateResults(reset: true) } } }
    @Published var category: Category = .all { didSet { if category != oldValue { updateResults(reset: true) } } }
    @Published private(set) var results: [Clip] = []
    @Published var selection: UUID?
    @Published var filterSensitive = !UserDefaults.standard.bool(forKey: "allowSensitiveText") {
        didSet { prefs.set(!filterSensitive, forKey: "allowSensitiveText") }
    }
    @Published var exclusions = UserDefaults.standard.dictionary(forKey: "excludedApps") as? [String: String] ?? [:] {
        didSet { prefs.set(exclusions, forKey: "excludedApps") }
    }
    private var foregroundID = ""
    @Published var paused = false
    @Published var wantsPersistence = true
    @Published var wantsPaste = true
    @Published var hasPermission = false
    @Published var shortcutReady = true
    @Published var launchAtLogin = false
    @Published var feedback = ""
    @Published var storageWarning = ""
    @Published var searching = false
    @Published var keepFavorites = true

    var accepted: Bool { prefs.bool(forKey: "accepted") }
    var count: Int { history.items.count }
    var favoriteCount: Int { history.items.filter(\.favorite).count }
    var selected: Clip? { results.first { $0.id == selection } }
    var pasteEnabled: Bool { wantsPaste && hasPermission }
    var actionTitle: String { pasteEnabled ? L("粘贴") : L("复制") }
    var isReady: Bool { active }

    func start() {
        guard accepted else { return }
        if shortcutEnabled { setShortcut(shortcutValue) }
        paused = prefs.bool(forKey: "paused")
        wantsPaste = !prefs.bool(forKey: "copyOnly")
        wantsPersistence = !prefs.bool(forKey: "sessionOnly")
        onStatus()
        guard wantsPersistence else { finishLoading(History()); return }
        page = .loading
        storage.async { [weak self] in
            guard let self else { return }
            do {
                let saved = try self.archive.start(Vault.open())
                DispatchQueue.main.async {
                    self.storageReady = true
                    self.finishLoading(saved)
                }
            } catch {
                DispatchQueue.main.async {
                    self.storageWarning = L("无法解锁本机历史，当前只在内存中记录。原文件未修改，请检查钥匙串后重启。")
                    self.finishLoading(History())
                }
            }
        }
    }

    func consent() {
        guard !accepted else { return }
        prefs.set(!wantsPersistence, forKey: "sessionOnly")
        prefs.set(true, forKey: "accepted")
        start()
    }

    private func finishLoading(_ saved: History) {
        history = saved
        active = true
        enforceRetention()
        maintenance = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            self?.enforceRetention()
        }
        page = .list
        updateResults(reset: true)
        if !paused { startWatching() }
        hasPermission = AutoPaste.permitted
        launchAtLogin = SMAppService.mainApp.status == .enabled
        onStatus()
        focusSearch()
    }

    private func startWatching() {
        guard active && !paused else { return }
        // Never import the user's pre-launch or paused clipboard.
        lastChange = NSPasteboard.general.changeCount
        foregroundID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        listening = true
        timer?.invalidate()
        let polling = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in self?.poll() }
        polling.tolerance = 0.08
        RunLoop.main.add(polling, forMode: .common)
        timer = polling
    }

    func stop() {
        listening = false
        timer?.invalidate()
        maintenance?.invalidate()
        searchTask?.cancel()
        storage.sync {} // Finish queued writes before a normal quit.
    }

    func togglePause() {
        guard active else { return }
        paused.toggle()
        prefs.set(paused, forKey: "paused")
        if paused {
            listening = false
            timer?.invalidate()
        } else { startWatching() }
        onStatus()
    }

    // If focus changes between a copy and the next tick, discard changes from the excluded app.
    func foregroundChanged(to id: String) {
        if listening && Privacy.excluded(foregroundID, by: exclusions) {
            lastChange = NSPasteboard.general.changeCount
        }
        foregroundID = id
    }

    func poll() {
        guard listening, !paused else { return }
        let board = NSPasteboard.general
        let change = board.changeCount
        guard change != lastChange else { return }
        lastChange = change
        let app = NSWorkspace.shared.frontmostApplication
        let bundle = app?.bundleIdentifier ?? ""
        guard !Privacy.excluded(bundle, by: exclusions), !Privacy.excluded(foregroundID, by: exclusions) else { return }
        let read = Board.read(board, bundle: bundle)
        guard board.changeCount == change, listening else { return }
        switch read {
        case .value(let payload):
            if filterSensitive, case .text(let text) = payload, Privacy.sensitive(text) { return }
            if history.record(payload, from: app?.localizedName ?? L("系统"), rule: retention) { saveChange() }
            else { notify(L("记录过大或收藏已满，未收录")) }
        case .tooLarge: notify(L("单条超过 16 MB，未收录"))
        case .unreadable: notify(L("无法读取这次复制的内容"))
        case .skip: break
        }
    }

    func open(settings: Bool) {
        recording = false
        guard active else { return }
        hasPermission = AutoPaste.permitted
        enforceRetention()
        presentation &+= 1
        poll() // Also handle a copy immediately followed by Ctrl+V.
        launchAtLogin = SMAppService.mainApp.status == .enabled
        page = settings ? .settings : .list
        query = ""
        category = .all
        updateResults(reset: true)
        focusSearch()
    }

    func focusSearch() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.page == .list, let field = self.searchField,
                  let window = field.window, window.isKeyWindow, field.currentEditor() == nil else { return }
            window.makeFirstResponder(field)
        }
    }

    func escape() {
        if recording { recording = false; return }
        switch page {
        case .confirmClear: page = .settings
        case .ocr: page = .detail
        case .detail, .settings: page = .list; focusSearch()
        case .list where !query.isEmpty: query = ""; focusSearch()
        default: onClose()
        }
    }

    func changeCategory(by offset: Int) {
        let all = Category.allCases
        let i = all.firstIndex(of: category) ?? 0
        category = all[(i + offset + all.count) % all.count]
        focusSearch()
    }

    func move(by offset: Int) {
        guard !results.isEmpty, !searching else { return }
        let index = results.firstIndex(where: { $0.id == selection }) ?? 0
        selection = results[min(max(0, index + offset), results.count - 1)].id
    }

    func favorite(_ clip: Clip) {
        history.toggleFavorite(clip.id)
        saveChange()
        focusSearch()
    }

    func remove(_ clip: Clip) {
        history.delete(clip.id)
        saveChange()
        if page == .detail { page = .list }
        focusSearch()
    }

    func clear() {
        history.clear(keepFavorites: keepFavorites)
        saveChange()
        page = .list
        category = .all
        query = ""
        notify(keepFavorites ? L("已清除未收藏记录") : L("历史记录已清空"))
        focusSearch()
    }

    func detail(_ clip: Clip) {
        selection = clip.id
        page = .detail
    }

    func use(_ item: Clip?, copyOnly: Bool = false) {
        guard let item, !searching, results.contains(where: { $0.id == item.id }) else { return }
        send(item.payload, copyOnly: copyOnly, sourceItem: item)
    }

    private func send(_ payload: Payload, copyOnly: Bool, sourceItem: Clip? = nil) {
        let board = NSPasteboard.general
        let ok = Board.write(payload, to: board)
        lastChange = board.changeCount
        guard ok else { notify(L("未能写入系统剪贴板，请重试")); return }
        if let item = sourceItem, !paused, history.items.first?.id != item.id {
            history.record(item.payload, from: item.source, rule: retention)
            saveChange()
        }
        onChoose(!copyOnly && wantsPaste && AutoPaste.permitted, lastChange)
    }

    private func saveChange() {
        updateResults(reset: false)
        guard storageReady else { return }
        let snapshot = history
        storage.async { [weak self] in
            guard let self else { return }
            do {
                try self.archive.sync(snapshot)
                DispatchQueue.main.async { self.storageWarning = "" }
            } catch {
                DispatchQueue.main.async { self.storageWarning = L("本机文件同步失败，部分更改（包括删除）尚未写入磁盘。") }
            }
        }
    }

    private func updateResults(reset: Bool) {
        revision += 1
        let current = revision
        searchTask?.cancel()
        let oldIndex = reset ? 0 : results.firstIndex(where: { $0.id == selection }) ?? 0
        let previous = reset ? nil : selection
        let apply: ([Clip]) -> Void = { [weak self] matches in
            guard let self, current == self.revision else { return }
            self.searchTask = nil
            self.results = matches
            self.searching = false
            if matches.contains(where: { $0.id == previous }) { self.selection = previous }
            else {
                self.selection = matches.isEmpty ? nil : matches[min(oldIndex, matches.count - 1)].id
                if self.page == .detail || self.page == .ocr { self.page = .list; self.focusSearch() }
            }
        }
        guard !query.isEmpty else {
            apply(history.results(category: category, query: ""))
            return
        }
        searching = true
        let snapshot = history, filter = category, input = query
        let task = DispatchWorkItem {
            let matches = snapshot.results(category: filter, query: input)
            DispatchQueue.main.async { apply(matches) }
        }
        searchTask = task
        searchQueue.asyncAfter(deadline: .now() + .milliseconds(55), execute: task)
    }

    func notify(_ message: String) {
        let id = UUID()
        feedbackID = id
        feedback = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            if self?.feedbackID == id { self?.feedback = "" }
        }
    }

    func togglePaste() {
        wantsPaste.toggle()
        prefs.set(!wantsPaste, forKey: "copyOnly")
    }

    func toggleLogin() {
        do {
            let service = SMAppService.mainApp
            if service.status == .enabled { try service.unregister() } else { try service.register() }
            launchAtLogin = service.status == .enabled
            if service.status == .requiresApproval { notify(L("请在「系统设置 → 登录项」中允许")) }
        } catch { notify(L("设置失败，请先把拾贴移到「应用程序」")) }
    }
}
