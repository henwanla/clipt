import SwiftUI
import AppKit
import ImageIO

extension Color {
    static let pine = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(srgbRed: 0.31, green: 0.86, blue: 0.73, alpha: 1)
            : NSColor(srgbRed: 0.012, green: 0.43, blue: 0.36, alpha: 1)
    })
}

struct Tool: View {
    let symbol: String
    let title: String
    var color: Color = .secondary
    let action: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 14, weight: .medium))
                .foregroundStyle(over ? Color.pine : color)
                .frame(width: 29, height: 29)
                .background(over ? Color.primary.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 7))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { over = $0 }.help(title).accessibilityLabel(title)
    }
}

struct KeyCap: View {
    let title: String
    var body: some View {
        Text(title).font(.system(size: 11, weight: .medium, design: .rounded)).lineLimit(1).minimumScaleFactor(0.85)
            .padding(.horizontal, 6).frame(minWidth: 20, minHeight: 20)
            .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.primary.opacity(0.07), lineWidth: 0.7))
    }
}

struct Mark: View {
    let size: CGFloat
    var body: some View {
        Image(nsImage: NSApp.applicationIconImage).resizable().interpolation(.high).frame(width: size, height: size)
    }
}

struct RootPanel: View {
    static let size = CGSize(width: 558, height: 486)
    @ObservedObject var model: Library

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            LinearGradient(colors: [.pine.opacity(0.045), .clear], startPoint: .topLeading, endPoint: .center)
            if model.presented {
                switch model.page {
                case .welcome: Welcome(model: model)
                case .permission(let guide): AccessExplanation(model: model, guide: guide)
                case .loading: VStack(spacing: 16) { ProgressView().controlSize(.small); Text(L("正在解锁本机历史…")).foregroundStyle(.secondary) }
                case .list: HistoryPanel(model: model)
                case .ocr: OCRPanel(model: model)
                case .settings: Options(model: model)
                case .detail: if let item = model.selected { Detail(model: model, clip: item) }
                case .confirmClear: ClearPanel(model: model)
                }
            }
        }
        .environment(\.locale, model.language.locale)
        .id(model.language)
        .frame(width: Self.size.width, height: Self.size.height)
        .font(.system(size: 13))
        .tint(.pine)
        .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(Color.primary.opacity(0.15), lineWidth: 1))
    }
}

private struct SearchInput: NSViewRepresentable {
    let model: Library
    let text: String
    final class Coordinator: NSObject, NSTextFieldDelegate {
        let model: Library
        init(_ model: Library) { self.model = model }
        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            model.query = field.stringValue
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(model) }
    func makeNSView(context: Context) -> NSTextField {
        let input = NSTextField()
        input.placeholderString = L("搜索内容、文件名或来源应用")
        input.isEditable = true
        input.isSelectable = true
        input.isBordered = false
        input.drawsBackground = false
        input.focusRingType = .none
        input.usesSingleLineMode = true
        input.lineBreakMode = .byTruncatingTail
        input.font = .systemFont(ofSize: 16)
        input.delegate = context.coordinator
        input.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        input.setAccessibilityLabel(L("搜索历史"))
        model.searchField = input
        model.focusSearch()
        return input
    }
    func updateNSView(_ field: NSTextField, context: Context) {
        if field.stringValue != text && (field.currentEditor() as? NSTextView)?.hasMarkedText() != true { field.stringValue = text }
    }
}

private struct HistoryPanel: View {
    @ObservedObject var model: Library
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.system(size: 18, weight: .medium)).foregroundStyle(Color.pine)
                SearchInput(model: model, text: model.query).frame(height: 22)
                if !model.query.isEmpty {
                    Tool(symbol: "xmark.circle.fill", title: L("清空搜索  Esc")) { model.query = ""; model.focusSearch() }
                }
                HStack(spacing: 3) {
                    Tool(symbol: model.recordingPaused ? "play.circle.fill" : "pause.circle", title: model.recordingPaused ? L("继续记录") : L("暂停记录"),
                         color: model.recordingPaused ? .orange : .secondary) { model.togglePause(); model.focusSearch() }
                    Tool(symbol: "gearshape", title: L("设置  ⌘,")) { model.page = .settings }
                    Tool(symbol: "xmark", title: L("收起  Esc")) { model.onClose() }
                }
            }.padding(.leading, 22).padding(.trailing, 14).frame(height: 61)
            HStack(spacing: 3) {
                ForEach(Category.allCases, id: \.self) { category in
                    let on = category == model.category
                    Button {
                        model.category = category; model.focusSearch()
                    } label: {
                        HStack(spacing: 5) {
                            if category == .favorites { Image(systemName: "star.fill").font(.system(size: 10)) }
                            Text(category.label).lineLimit(1).minimumScaleFactor(0.78)
                        }
                        .font(.system(size: 12, weight: on ? .semibold : .regular))
                        .foregroundStyle(on ? Color.pine : Color.secondary)
                        .padding(.horizontal, 8).frame(height: 27)
                        .background(on ? Color.pine.opacity(0.13) : Color.clear, in: Capsule())
                        .contentShape(Capsule())
                    }.buttonStyle(.plain)
                }
                Spacer()
                if model.searching { ProgressView().controlSize(.mini) }
                else { Text(L("%d 项", model.results.count)).monospacedDigit().font(.system(size: 12)).foregroundStyle(.secondary) }
            }.padding(.leading, 15).padding(.trailing, 22).padding(.bottom, 12)
            Divider().padding(.horizontal, 14)
            if model.recordingPaused || !model.storageWarning.isEmpty || (model.shortcutEnabled && !model.shortcutReady) {
                Button { if model.accessPaused { model.togglePause() } else { model.page = .settings } } label: {
                    HStack {
                        Image(systemName: "exclamationmark.circle")
                        Text(banner)
                        Spacer(); Image(systemName: "chevron.right")
                    }.foregroundStyle(.orange).font(.system(size: 12)).padding(.horizontal, 20).padding(.vertical, 7)
                }.buttonStyle(.plain)
            }
            if model.results.isEmpty { empty }
            else { rows.id(model.presentation) }
            Divider()
            footer
        }
    }

    private var banner: String {
        if model.accessPaused { return L("剪贴板访问已暂停，点此查看原因并继续") }
        if !model.storageWarning.isEmpty { return model.storageWarning }
        return model.paused ? L("已暂停记录，新复制的内容不会收录") : L("热键不可用，点此重新设置")
    }

    private var empty: some View {
        let searching = !model.query.isEmpty
        let favorites = model.category == .favorites
        return VStack(spacing: 11) {
            Image(systemName: searching ? "magnifyingglass" : (favorites ? "star" : "doc.on.clipboard"))
                .font(.system(size: 27, weight: .medium)).foregroundStyle(Color.pine)
                .frame(width: 61, height: 61).background(Color.pine.opacity(0.09), in: RoundedRectangle(cornerRadius: 19))
            Text(searching ? L("没有匹配的记录") : (favorites ? L("还没有收藏") : L("暂无记录")))
                .font(.system(size: 16, weight: .semibold))
            if searching {
                Button(L("清空搜索")) { model.query = ""; model.focusSearch() }.buttonStyle(.link)
            } else if model.recordingPaused {
                Button(L("继续记录")) { model.togglePause() }.buttonStyle(.link)
            } else {
                Text(favorites ? L("选中一条记录，按 ⌘ P 或点击星标。") : L("用 ⌘ C 复制新内容，然后用 %@ 打开拾贴。", model.shortcutEnabled && model.shortcutReady ? model.shortcutName : L("菜单栏图标")))
                    .foregroundStyle(.secondary)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var rows: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(Array(model.results.enumerated()), id: \.element.id) { index, clip in
                        ClipRow(model: model, clip: clip, index: index).id(clip.id)
                    }
                }.padding(.horizontal, 10).padding(.vertical, 7)
            }.onChange(of: model.selection, initial: true) { _, id in
                if let id { reader.scrollTo(id) }
            }.opacity(model.searching ? 0.6 : 1).allowsHitTesting(!model.searching)
        }
    }

    private var footer: some View {
        HStack(spacing: 7) {
            Mark(size: 25)
            if !model.feedback.isEmpty { Text(model.feedback).foregroundStyle(Color.pine).lineLimit(1) }
            else if model.wantsPaste && !model.hasPermission {
                Button(L("开启自动粘贴")) { model.page = .settings }.buttonStyle(.link)
            } else { Text(L("拾贴")).fontWeight(.medium); KeyCap(title: model.shortcutName) }
            Spacer(minLength: 4)
            KeyCap(title: "↑↓"); Text(L("选择"))
            KeyCap(title: "⌘Y"); Text(L("预览"))
            KeyCap(title: "↩"); Text(model.actionTitle).foregroundStyle(Color.pine).fontWeight(.semibold)
        }.padding(.horizontal, 16).frame(height: 44).font(.system(size: 12)).foregroundStyle(.secondary)
    }
}

private struct ClipRow: View {
    @ObservedObject var model: Library
    let clip: Clip
    let index: Int
    @State private var hover = false
    var chosen: Bool { model.selection == clip.id }
    var body: some View {
        HStack(spacing: 4) {
            Button { model.use(clip) } label: {
                HStack(spacing: 12) {
                    ClipBadge(clip: clip)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: clip.payload.summary).lineLimit(1).font(.system(size: 14, weight: .medium))
                        HStack(spacing: 6) {
                            Text(verbatim: clip.source).lineLimit(1)
                            Text("·")
                            Text(clip.date, format: .relative(presentation: .named, unitsStyle: .abbreviated)).lineLimit(1)
                        }.font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 2)
                }.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
            }.buttonStyle(.plain)
            if clip.payload.category == .image || clip.payload.imageFile != nil {
                Button { model.recognize(clip) } label: {
                    Label(L("识别文字"), systemImage: "text.viewfinder").font(.caption)
                }.buttonStyle(.borderless).help(L("识别文字") + "  ⇧↩").accessibilityIdentifier("extract-text")
            }
            if chosen || hover {
                Tool(symbol: "eye", title: L("预览  ⌘Y")) { model.detail(clip) }
            }
            if chosen || hover || clip.favorite {
                Tool(symbol: clip.favorite ? "star.fill" : "star", title: clip.favorite ? L("取消收藏  ⌘P") : L("收藏  ⌘P"),
                     color: clip.favorite ? .orange : .secondary) { model.favorite(clip) }
            }
            if index < 9 { KeyCap(title: "⌘\(index + 1)").foregroundStyle(chosen ? Color.pine : .secondary).allowsHitTesting(false) }
        }.padding(.horizontal, 11).frame(height: 54)
        .background(chosen ? Color.pine.opacity(0.12) : Color.primary.opacity(hover ? 0.05 : 0), in: RoundedRectangle(cornerRadius: 11))
        .onHover { hover = $0 }
        .contextMenu {
            Button(model.actionTitle) { model.use(clip) }
            if clip.payload.imageFile != nil { Button(L("识别文字")) { model.recognize(clip) } }
            Button(model.plainTitle(clip) + "  ⇧↩") { model.plain(clip) }
            Button(L("仅复制")) { model.use(clip, copyOnly: true) }
            Button(L("预览")) { model.detail(clip) }
            Button(clip.favorite ? L("取消收藏") : L("收藏")) { model.favorite(clip) }
            Divider()
            Button(L("删除记录"), role: .destructive) { model.remove(clip) }
        }
    }
}

private struct ClipBadge: View {
    let clip: Clip
    var color: Color {
        switch clip.payload.category {
        case .files: return .blue
        case .link: return .indigo
        case .image: return .purple
        default: return .pine
        }
    }
    var body: some View {
        ZStack {
            color.opacity(0.10)
            Image(systemName: clip.payload.category.icon).font(.system(size: 16, weight: .medium)).foregroundStyle(color)
            if case .image(let bytes, _, _, _) = clip.payload {
                Picture(id: clip.id, data: bytes, small: true)
            }
        }.frame(width: 36, height: 36).clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

struct Picture: View {
    let id: UUID
    let data: Data
    let small: Bool
    @State private var image: CGImage?
    var body: some View {
        ZStack {
            if let image { Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: small ? .fill : .fit) }
            else { Color.clear }
        }.task(id: id) {
            let result = await Thumbnails.shared.image(id: id, data: data, small: small)
            if !Task.isCancelled { image = result }
        }.onDisappear { image = nil }
    }
}
