import SwiftUI
import AppKit

struct Primary: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.white)
            .padding(.horizontal, 22).frame(height: 37)
            .background(Color(red: 0.02, green: 0.44, blue: 0.37), in: RoundedRectangle(cornerRadius: 10))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct Welcome: View {
    @ObservedObject var model: Library
    var body: some View {
        VStack(spacing: 14) {
            LanguagePicker(model: model)
            Divider()
            HStack(spacing: 12) {
                Mark(size: 61)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("欢迎使用拾贴")).font(.system(size: 22, weight: .bold))
                    Text(L("把刚才复制的内容，再找回来。")).foregroundStyle(.secondary)
                }
                Spacer()
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 13) {
                    line("keyboard", L("按 Ctrl + V 打开历史，⌘ + V 仍然照常粘贴。"))
                    line("doc.on.clipboard", L("点击「开始记录」后，只读取之后复制的内容。系统可能在下次复制时询问剪贴板权限，不允许则无法新增历史。"))
                    line("hand.raised", L("自动粘贴是可选功能。仅在设置中主动开启时才会请求辅助功能权限。"))
                    line("lock.shield", L("数据仅留在本机。会跳过标记为机密的内容，但无法识别所有密码。复制敏感信息前请暂停记录。"))
                    Toggle(L("退出后保留历史（本机加密，密钥存入钥匙串）"), isOn: $model.wantsPersistence)
                        .toggleStyle(.checkbox).padding(.top, 2).accessibilityIdentifier("keep-history")
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 6)
            }
            Divider()
            HStack {
                Button(L("退出")) { NSApp.terminate(nil) }.buttonStyle(.plain).foregroundStyle(.secondary)
                Spacer()
                Button(L("开始记录")) { model.consent() }.buttonStyle(Primary()).accessibilityIdentifier("start-recording")
            }
        }.padding(.horizontal, 33).padding(.vertical, 22)
    }
    private func line(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol).frame(width: 23, height: 18).font(.system(size: 16)).foregroundStyle(Color.pine)
            Text(text).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct PageHeader: View {
    let title: String
    let back: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Tool(symbol: "chevron.left", title: L("返回  Esc"), action: back)
            Text(title).font(.system(size: 16, weight: .semibold))
            Spacer()
            KeyCap(title: "Esc").foregroundStyle(.secondary)
        }.padding(.horizontal, 16).frame(height: 56)
    }
}

struct Options: View {
    @ObservedObject var model: Library
    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: L("拾贴设置")) { model.recording = false; model.escape() }
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 13) {
                    LanguagePicker(model: model)
                    Divider()
                    shortcut
                    Divider()
                    option(L("自动粘贴"), note: L("关闭后，选中记录只复制，再按 ⌘ V 粘贴。"), enabled: model.wantsPaste, action: model.togglePaste)
                    if model.wantsPaste && !model.hasPermission {
                        HStack {
                            Image(systemName: "hand.raised").foregroundStyle(Color.pine)
                            Text(L("需在「隐私与安全性 → 辅助功能」中允许拾贴。"))
                            Spacer()
                            Button(L("去授权")) { model.page = .permission(.accessibility) }.controlSize(.small)
                            Button(L("刷新")) { model.hasPermission = AutoPaste.permitted }.controlSize(.small)
                        }.font(.system(size: 12)).padding(10).background(Color.pine.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    }
                    option(L("登录时启动"), note: L("建议先将拾贴移到「应用程序」。"), enabled: model.launchAtLogin, action: model.toggleLogin)
                    option(L("暂停记录"), note: L("暂停期间的内容不会在恢复后补录。"), enabled: model.recordingPaused, action: model.togglePause)
                    Divider()
                    PrivacyOptions(model: model)
                    Divider()
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L("本机历史 · %d 项，已收藏 %d 项", model.count, model.favoriteCount)).fontWeight(.medium)
                            Text(model.encrypted ? L("本机加密保存 · 单项最多 16 MiB") : L("仅存内存 · 退出后清空"))
                                .font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(L("清理历史…")) { model.keepFavorites = true; model.page = .confirmClear }.disabled(model.count == 0)
                    }
                    StorageUsage(model: model)
                    RetentionOptions(model: model)
                    Toggle(L("下次启动时重新选择存储方式"), isOn: $model.reviewStorage).toggleStyle(.checkbox)
                    if !model.storageWarning.isEmpty { Text(model.storageWarning).foregroundStyle(.orange).font(.caption) }
                    Divider()
                    UpdateOptions(close: model.onClose)
                }.padding(.horizontal, 24).padding(.vertical, 15)
            }
            Divider()
            HStack {
                Text(model.feedback.isEmpty ? L("仅面板内：⌘ P 收藏 · ⌥ ↩ 仅复制 · ⌘ ⌫ 删除") : model.feedback)
                    .foregroundStyle(.secondary).font(.system(size: 12))
                Spacer()
                Button(L("退出拾贴")) { NSApp.terminate(nil) }.buttonStyle(.plain).foregroundStyle(.secondary)
            }.padding(.horizontal, 23).frame(height: 39)
        }
    }
    private var shortcut: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text(L("打开历史")).fontWeight(.medium)
                Spacer()
                Button {
                    model.shortcutError = ""; model.recording.toggle()
                } label: {
                    Text(model.recording ? L("请按新组合…") : (model.shortcutEnabled ? model.shortcutValue.title : L("点击录入")))
                        .font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(Color.pine)
                        .padding(.horizontal, 14).frame(minWidth: 106, minHeight: 30)
                        .background(Color.pine.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.pine.opacity(model.recording ? 1 : 0.18)))
                }.buttonStyle(.plain).help(L("点击后按下要使用的快捷键"))
                Button(L("恢复默认")) { model.setShortcut(.standard) }.controlSize(.small)
                if model.shortcutEnabled {
                    if !model.shortcutReady { Button(L("重试")) { model.setShortcut(model.shortcutValue) }.controlSize(.small) }
                    Button(L("关闭热键")) { model.disableShortcut() }.controlSize(.small)
                } else { Button(L("启用")) { model.setShortcut(model.shortcutValue) }.controlSize(.small) }
            }
            if !model.shortcutError.isEmpty { Text(model.shortcutError).font(.system(size: 12)).foregroundStyle(.orange) }
            else {
                Text(model.recording ? L("按住修饰键，再按字母或数字。Esc 取消。") : L("点击组合键修改。默认 Ctrl + V；不替换 ⌘ V。"))
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }
    private func option(_ title: String, note: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).fontWeight(.medium)
                Text(note).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle(title, isOn: Binding(get: { enabled }, set: { _ in action() })).toggleStyle(.switch).labelsHidden().controlSize(.small)
        }
    }
}

struct ClearPanel: View {
    @ObservedObject var model: Library
    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "trash").font(.system(size: 28)).foregroundStyle(.red)
            Text(L("清理历史记录？")).font(.system(size: 20, weight: .semibold))
            Text(L("将删除 %d 条记录，此操作无法撤销。\n不会删除原文件，也不会清空系统剪贴板。", model.count - (model.keepFavorites ? model.favoriteCount : 0)))
                .foregroundStyle(.secondary).multilineTextAlignment(.center).lineSpacing(5)
            Toggle(L("保留 %d 条收藏", model.favoriteCount), isOn: $model.keepFavorites).toggleStyle(.checkbox)
            HStack(spacing: 12) {
                Button(L("取消")) { model.escape() }
                Button(L("确认删除"), role: .destructive) { model.clear() }.disabled(model.keepFavorites && model.favoriteCount == model.count)
            }.controlSize(.large).padding(.top, 7)
        }
    }
}

struct Detail: View {
    @ObservedObject var model: Library
    let clip: Clip
    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: L("%@预览", clip.payload.category.label)) { model.escape() }
            Divider()
            HStack {
                Text(verbatim: clip.source).lineLimit(1); Text("·")
                Text(clip.date.formatted(date: .abbreviated, time: .shortened))
                Spacer()
                Text(ByteCountFormatter.string(fromByteCount: Int64(clip.payload.cost), countStyle: .file))
            }.foregroundStyle(.secondary).font(.system(size: 12)).padding(.horizontal, 22).frame(height: 40)
            Group {
                if case .image(let bytes, _, _, _) = clip.payload {
                    Picture(id: clip.id, data: bytes, small: false).padding(10)
                } else {
                    ScrollView {
                        let text = clip.payload.searchText
                        VStack(alignment: .leading, spacing: 12) {
                            Text(verbatim: String(text.prefix(16000)))
                                .font(.system(size: 13, design: .monospaced)).textSelection(.enabled).lineSpacing(4)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if text.utf8.count > 16000, text.count > 16000 {
                                Text(L("仅预览前 16,000 字符，复制时保留全文。")) .foregroundStyle(.secondary)
                            }
                        }.padding(15)
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .textBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 18)
            HStack(spacing: 12) {
                Tool(symbol: "trash", title: L("删除记录  ⌘⌫")) { model.remove(clip) }
                Tool(symbol: clip.favorite ? "star.fill" : "star", title: L("切换收藏  ⌘P"), color: clip.favorite ? .orange : .secondary) { model.favorite(clip) }
                Spacer()
                if clip.payload.imageFile != nil {
                    Tool(symbol: "text.viewfinder", title: L("识别文字")) { model.recognize(clip) }
                }
                Button(model.plainTitle(clip) + " ⇧↩") { model.plain(clip) }.controlSize(.small)
                if model.pasteEnabled { Button(L("仅复制")) { model.use(clip, copyOnly: true) }.buttonStyle(.plain) }
                Button("\(model.actionTitle)  ↩") { model.use(clip) }.buttonStyle(Primary())
            }.padding(.horizontal, 21).frame(height: 68)
        }
    }
}

struct OCRPanel: View {
    @ObservedObject var model: Library
    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: L("识别文字")) { model.escape() }
            HStack {
                Picker(L("识别语言"), selection: $model.ocrLanguage) {
                    ForEach(OCRLanguage.allCases, id: \.self) { language in Text(verbatim: language.label).tag(language) }
                }.frame(maxWidth: 285)
                Spacer()
                Button(L("重新识别")) { if let item = model.selected { model.recognize(item) } }.disabled(model.recognizing)
            }.padding(.horizontal, 21).padding(.bottom, 12)
            Divider()
            Group {
                if model.recognizing {
                    VStack(spacing: 12) { ProgressView().controlSize(.small); Text(L("正在本机识别…")) }
                } else if !model.ocrError.isEmpty {
                    VStack(spacing: 12) {
                        Text(model.ocrError)
                        Button(L("重试")) { if let clip = model.selected { model.recognize(clip) } }
                    }
                } else {
                    ScrollView {
                        Text(verbatim: model.ocrText).font(.system(size: 14, design: .monospaced))
                            .textSelection(.enabled).lineSpacing(5).frame(maxWidth: .infinity, alignment: .leading).padding(16)
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .textBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 12)).padding(16)
            HStack(spacing: 12) {
                Text(model.fastOCR ? L("快速模式可能漏掉中文。可切换识别语言后重试。") : L("识别结果仅供预览，不自动保存。请核对后使用。")).font(.caption).foregroundStyle(.secondary)
                Spacer()
                if model.pasteEnabled { Button(L("仅复制")) { model.sendOCR(copyOnly: true) }.disabled(model.ocrText.isEmpty) }
                Button(model.actionTitle + "  ↩") { model.sendOCR() }.buttonStyle(Primary())
                    .disabled(model.ocrText.isEmpty).opacity(model.ocrText.isEmpty ? 0.4 : 1)
            }.padding(.horizontal, 22).padding(.bottom, 17)
        }
    }
}
