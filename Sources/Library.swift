import AppKit
import ServiceManagement
import SwiftUI

enum Page: Equatable { case welcome, permission(AccessGuide), loading, list, detail, ocr, settings, confirmClear }

final class Library: ObservableObject {
    private let prefs = UserDefaults.standard
    private let storage = DispatchQueue(label: "local.clipnest.storage", qos: .utility)
    private let searchQueue = DispatchQueue(label: "local.clipnest.search", qos: .userInitiated)
    private let archive = Archive()
    private let pending = PendingHistory()
    private let pasteboard: () -> NSPasteboard
    private let policy: (NSPasteboard) -> ClipboardAccess
    private var clipboardConfirmed = false
    private let buildID = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
    @Published private(set) var accessPaused = false
    @Published private(set) var presented = false
    @Published private(set) var diskBytes = 0
    @Published var language = AppLanguage.saved {
        didSet {
            prefs.set(language.rawValue, forKey: AppLanguage.preference)
            Translations.shared.select(language)
            feedback = ""; shortcutError = ""; recording = false
            onStatus()
        }
    }
    init(pasteboard: @escaping () -> NSPasteboard = { .general },
         policy: @escaping (NSPasteboard) -> ClipboardAccess = Board.access) {
        self.pasteboard = pasteboard
        self.policy = policy
        wantsPersistence = prefs.bool(forKey: "accepted") && !prefs.bool(forKey: "sessionOnly")
    }
    var onNeedsAttention: () -> Void = {}
    var payloadBytes: Int { history.bytes }
    var encrypted: Bool { storageReady }
    var recordingPaused: Bool { paused || accessPaused }
    var clipboardChange: Int { pasteboard().changeCount }
    var isAccessDenied: Bool { policy(pasteboard()) == .deny }

    private var searchTask: DispatchWorkItem?
    private var history = History()
    private var lastChange = 0
    private var timer: Timer?
    private var maintenance: Timer?
    @Published private(set) var retention = Retention(limit: UserDefaults.standard.integer(forKey: "historyLimit"),
                                                     days: UserDefaults.standard.integer(forKey: "historyDays"),
                                                     budgetMiB: UserDefaults.standard.object(forKey: "historyMiB") as? Int ?? 64) ?? .standard

    func previewRemoval(_ rule: Retention) -> Int {
        var preview = history
        return preview.prune(rule)
    }

    func applyRetention(_ rule: Retention, expected: Int) {
        guard previewRemoval(rule) == expected else { updateResults(reset: false); return }
        retention = rule
        prefs.set(rule.limit, forKey: "historyLimit")
        prefs.set(rule.days, forKey: "historyDays")
        prefs.set(rule.budgetMiB, forKey: "historyMiB")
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
    @Published var ocrLanguage = OCRLanguage(rawValue: UserDefaults.standard.string(forKey: "ocrLanguage") ?? "") ?? .automatic {
        didSet {
            prefs.set(ocrLanguage.rawValue, forKey: "ocrLanguage")
            if oldValue != ocrLanguage, page == .ocr, let selected { recognize(selected) }
        }
    }
    @Published private(set) var fastOCR = false
    private var job: OCRJob?
    private var reading: Task<Void, Never>?
    private var recognitionID = UUID()

    func cancelOCR() {
        job?.cancel(); job = nil
        fastOCR = false
        reading?.cancel()
        reading = nil
        recognitionID = UUID()
        recognizing = false
        ocrText = ""
        ocrError = ""
    }

    func recognize(_ clip: Clip) {
        guard results.contains(where: { $0.id == clip.id }) else { return }
        let input: OCRInput
        if case .image(let bytes, _, _, _) = clip.payload {
            input = .image(bytes)
        } else if let file = clip.payload.imageFile {
            // Authorization applies only to the exact selected file in this
            // preview. A retry or language change cannot approve a different ID.
            if page != .permission(.imageFile(clip.id)) && !(page == .ocr && selection == clip.id) {
                selection = clip.id
                page = .permission(.imageFile(clip.id))
                return
            }
            input = .approvedFile(file)
        } else { return }
        cancelOCR()
        let token = recognitionID
        selection = clip.id
        page = .ocr
        recognizing = true
        let scan = OCRJob(), language = ocrLanguage, id = clip.id
        job = scan
        reading = Task.detached(priority: .userInitiated) { [weak self] in
            let output = await OCRWorker.shared.read(input, language: language, job: scan)
            guard !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                guard let self, self.page == .ocr, self.recognitionID == token, self.selection == id else { return }
                self.recognizing = false; self.reading = nil; self.job = nil
                switch output {
                case .success(let result): self.ocrText = result.text; self.fastOCR = result.fast
                case .failure(LocalOCR.Failure.tooLarge): self.ocrError = L("图片文件超过 16 MiB，请裁剪后重试。")
                case .failure(LocalOCR.Failure.unsupported): self.ocrError = L("系统不支持该识别语言，请换一种语言。")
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
    @Published var reviewStorage = false {
        didSet { prefs.set(!reviewStorage, forKey: "explainedAccessV2") }
    }
    @Published var wantsPersistence = false
    @Published var wantsPaste = false
    @Published var hasPermission = false
    @Published var shortcutReady = true
    @Published var launchAtLogin = false
    @Published var feedback = ""
    @Published var storageWarning = ""
    @Published var searching = false
    @Published var keepFavorites = true

    var accepted: Bool { active || prefs.bool(forKey: "explainedAccessV2") }
    var count: Int { history.items.count }
    var favoriteCount: Int { history.items.filter(\.favorite).count }
    var selected: Clip? { results.first { $0.id == selection } }
    var pasteEnabled: Bool { wantsPaste && hasPermission }
    var actionTitle: String { pasteEnabled ? L("粘贴") : L("复制") }
    var isReady: Bool { active }

    func start(confirmed: Bool = false) {
        guard !active, page != .loading else { return }
        let plan = LaunchPlan(alreadyExplained: accepted, persist: wantsPersistence, justConfirmed: confirmed)
        guard plan.step != .welcome else { page = .welcome; return }
        if shortcutEnabled { setShortcut(shortcutValue) }
        paused = prefs.bool(forKey: "paused")
        wantsPaste = !prefs.bool(forKey: "copyOnly")
        clipboardConfirmed = confirmed
        onStatus()
        switch plan.step {
        case .welcome: break
        case .session: finishLoading(History())
        case .explainKeychain: page = .permission(.keychain)
        case .silentUnlock:
            // A new ad hoc signature or a previous refusal must never cause
            // even a background attempt to open the old Keychain item.
            if !buildID.isEmpty && prefs.string(forKey: "approvedVaultBuild") == buildID {
                unlock(interactive: false)
            } else {
                page = .permission(.keychain); onNeedsAttention()
            }
        }
    }

    private func unlock(interactive: Bool) {
        page = .loading
        storage.async { [weak self] in
            guard let self else { return }
            do {
                let saved = try self.archive.start(Vault.open(interactive: interactive))
                let size = self.archive.diskBytes
                DispatchQueue.main.async {
                    self.prefs.set(self.buildID, forKey: "approvedVaultBuild")
                    self.storageReady = true
                    self.diskBytes = size
                    self.finishLoading(saved)
                }
            } catch {
                DispatchQueue.main.async {
                    self.prefs.removeObject(forKey: "approvedVaultBuild")
                    if !interactive {
                        self.page = .permission(.keychain)
                        self.onNeedsAttention()
                    } else {
                        self.storageWarning = L("无法解锁本机历史，当前只在内存中记录。原文件未修改，请检查钥匙串后重启。")
                        self.finishLoading(History())
                    }
                }
            }
        }
    }

    func consent() {
        guard !accepted else { return }
        if !prefs.bool(forKey: "accepted") { prefs.set(true, forKey: "copyOnly") }
        prefs.set(!wantsPersistence, forKey: "sessionOnly")
        prefs.set(true, forKey: "accepted")
        prefs.set(true, forKey: "explainedAccessV2")
        start(confirmed: true)
    }

    func confirmPermission(_ guide: AccessGuide) {
        guard page == .permission(guide) else { return }
        switch guide {
        case .keychain: unlock(interactive: true)
        case .clipboard:
            page = .list
            clipboardConfirmed = true
            paused = false; prefs.set(false, forKey: "paused")
            startWatching(); onStatus(); focusSearch()
        case .accessibility:
            page = .settings
            wantsPaste = true; prefs.set(false, forKey: "copyOnly")
            if !AutoPaste.permitted { AutoPaste.askPermission() }
            hasPermission = AutoPaste.permitted
        case .login: page = .settings; changeLogin()
        case .imageFile(let id):
            guard let item = selected, item.id == id else { page = .list; return }
            recognize(item)
        }
    }

    func cancelPermission(_ guide: AccessGuide) {
        guard page == .permission(guide) else { return }
        switch guide {
        case .keychain:
            prefs.removeObject(forKey: "approvedVaultBuild")
            finishLoading(History()) // Do not touch the previous vault.
        case .clipboard, .imageFile: page = .list; focusSearch()
        case .accessibility, .login: page = .settings
        }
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
        let mode = policy(pasteboard())
        guard mode.mayRead(confirmed: clipboardConfirmed) else { suspendForAccess(); return }
        if mode == .allow { clipboardConfirmed = false }
        accessPaused = false
        // Never import the user's pre-launch or paused clipboard.
        lastChange = clipboardChange
        foregroundID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        listening = true
        timer?.invalidate()
        let polling = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in self?.poll() }
        polling.tolerance = 0.08
        RunLoop.main.add(polling, forMode: .common)
        timer = polling
    }

    private func suspendForAccess() {
        accessPaused = true; listening = false; clipboardConfirmed = false
        timer?.invalidate(); timer = nil
        onStatus()
    }

    func stop() {
        cancelOCR()
        listening = false
        timer?.invalidate()
        maintenance?.invalidate()
        searchTask?.cancel()
        storage.sync {} // Finish queued writes before a normal quit.
    }

    func togglePause() {
        guard active else { return }
        if recordingPaused && !policy(pasteboard()).mayRead(confirmed: false) {
            page = .permission(.clipboard)
            if !presented { onNeedsAttention() }
            return
        }
        paused = !recordingPaused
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
            lastChange = clipboardChange
        }
        foregroundID = id
    }

    func poll() {
        guard listening, !paused else { return }
        let board = pasteboard()
        let change = board.changeCount
        guard change != lastChange else { return }
        lastChange = change
        let app = NSWorkspace.shared.frontmostApplication
        let bundle = app?.bundleIdentifier ?? ""
        guard !Privacy.excluded(bundle, by: exclusions), !Privacy.excluded(foregroundID, by: exclusions) else { return }
        let mode = policy(board)
        guard mode.mayRead(confirmed: clipboardConfirmed) else { suspendForAccess(); return }
        // Do not issue another read if the user still requires per-copy prompts.
        let read = autoreleasepool { Board.read(board, bundle: bundle) }
        defer {
            let after = policy(board)
            if after == .allow { clipboardConfirmed = false }
            if after == .ask || after == .deny { suspendForAccess() }
        }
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

    func close() {
        recording = false; presented = false
        if page == .ocr || page == .detail { page = .list }
        revision += 1; searchTask?.cancel(); searchTask = nil
        searching = false; query = ""; results = []; selection = nil
        Task { await Thumbnails.shared.clear() }
    }

    func open(settings: Bool) {
        recording = false; presented = true
        guard active else { return }
        let resumeGuide = page == .permission(.clipboard)
        if accessPaused && policy(pasteboard()) == .allow { startWatching(); onStatus() }
        hasPermission = AutoPaste.permitted
        enforceRetention()
        presentation &+= 1
        poll() // Also handle a copy immediately followed by Ctrl+V.
        launchAtLogin = SMAppService.mainApp.status == .enabled
        page = settings ? .settings : (resumeGuide && recordingPaused ? .permission(.clipboard) : .list)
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
        case .permission(let guide): cancelPermission(guide)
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
        Task { await Thumbnails.shared.remove(clip.id) }
        saveChange()
        if page == .detail { page = .list }
        focusSearch()
    }

    func clear() {
        history.clear(keepFavorites: keepFavorites)
        Task { await Thumbnails.shared.clear() }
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
        let board = pasteboard()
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
        guard storageReady, pending.submit(history) else { return }
        storage.async { [weak self] in
            guard let self else { return }
            while let snapshot = self.pending.next() {
                var failed = false
                do { try self.archive.sync(snapshot) } catch { failed = true }
                let bytes = self.archive.diskBytes, error = failed
                DispatchQueue.main.async {
                    self.diskBytes = bytes
                    self.storageWarning = error ? L("本机文件同步失败，部分更改（包括删除）尚未写入磁盘。") : ""
                }
            }
        }
    }

    private func updateResults(reset: Bool) {
        guard presented else { return }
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
        if !wantsPaste { page = .permission(.accessibility); return }
        wantsPaste.toggle()
        prefs.set(!wantsPaste, forKey: "copyOnly")
    }

    func toggleLogin() {
        if launchAtLogin { changeLogin() } else { page = .permission(.login) }
    }

    private func changeLogin() {
        do {
            let service = SMAppService.mainApp
            if service.status == .enabled { try service.unregister() } else { try service.register() }
            launchAtLogin = service.status == .enabled
            if service.status == .requiresApproval { notify(L("请在「系统设置 → 登录项」中允许")) }
        } catch { notify(L("设置失败，请先把拾贴移到「应用程序」")) }
    }
}
