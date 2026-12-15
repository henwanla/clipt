import SwiftUI
import AppKit

private struct Primary: ButtonStyle {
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
        VStack(spacing: 0) {
            Mark(size: 85)
            Text("欢迎使用拾贴").font(.system(size: 24, weight: .bold)).padding(.top, 5)
            Text("把刚才复制的内容，再找回来。").foregroundStyle(.secondary).padding(.top, 6)
            VStack(alignment: .leading, spacing: 15) {
                line("keyboard", "按 Ctrl + V 打开历史，⌘ + V 仍然照常粘贴。")
                line("doc.on.clipboard", "开始后记录新复制的文字、链接、图片和文件路径。")
                line("lock.shield", "数据仅留在本机。会跳过标记为机密的内容，但无法识别所有密码。复制敏感信息前请暂停记录。")
            }.padding(.vertical, 22).frame(maxWidth: 414, alignment: .leading)
            Toggle("退出后保留历史（本机加密，密钥存入钥匙串）", isOn: $model.wantsPersistence)
                .toggleStyle(.checkbox).frame(maxWidth: 414, alignment: .leading)
            Divider().padding(.vertical, 21)
            HStack {
                Button("退出") { NSApp.terminate(nil) }.buttonStyle(.plain).foregroundStyle(.secondary)
                Spacer()
                Button("开始记录") { model.consent() }.buttonStyle(Primary())
            }.frame(maxWidth: 414)
        }.padding(.horizontal, 32)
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
            Tool(symbol: "chevron.left", title: "返回  Esc", action: back)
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
            PageHeader(title: "拾贴设置") { model.recording = false; model.escape() }
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 13) {
                    shortcut
                    Divider()
                    option("自动粘贴", note: "关闭后，选中记录只复制，再按 ⌘ V 粘贴。", enabled: model.wantsPaste, action: model.togglePaste)
                    if model.wantsPaste && !model.hasPermission {
                        HStack {
                            Image(systemName: "hand.raised").foregroundStyle(Color.pine)
                            Text("需在「隐私与安全性 → 辅助功能」中允许拾贴。")
                            Spacer()
                            Button("去授权") { AutoPaste.askPermission() }.controlSize(.small)
                            Button("刷新") { model.hasPermission = AutoPaste.permitted }.controlSize(.small)
                        }.font(.system(size: 12)).padding(10).background(Color.pine.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    }
                    option("登录时启动", note: "建议先将拾贴移到「应用程序」。", enabled: model.launchAtLogin, action: model.toggleLogin)
                    option("暂停记录", note: "暂停期间的内容不会在恢复后补录。", enabled: model.paused, action: model.togglePause)
                    Divider()
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("本机历史 · \(model.count) 项，已收藏 \(model.favoriteCount) 项").fontWeight(.medium)
                            Text(model.wantsPersistence ? "本机加密保存 · 最多 200 项 / 64 MB · 单项 16 MB" : "仅本次运行 · 退出后清空 · 最多 200 项 / 64 MB")
                                .font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("清理历史…") { model.keepFavorites = true; model.page = .confirmClear }.disabled(model.count == 0)
                    }
                    if !model.storageWarning.isEmpty { Text(model.storageWarning).foregroundStyle(.orange).font(.caption) }
                }.padding(.horizontal, 24).padding(.vertical, 15)
            }
            Divider()
            HStack {
                Text(model.feedback.isEmpty ? "仅面板内：⌘ P 收藏 · ⌥ ↩ 仅复制 · ⌘ ⌫ 删除" : model.feedback)
                    .foregroundStyle(.secondary).font(.system(size: 12))
                Spacer()
                Button("退出拾贴") { NSApp.terminate(nil) }.buttonStyle(.plain).foregroundStyle(.secondary)
            }.padding(.horizontal, 23).frame(height: 39)
        }
    }
    private var shortcut: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("打开历史").fontWeight(.medium)
                Spacer()
                Button {
                    model.shortcutError = ""; model.recording.toggle()
                } label: {
                    Text(model.recording ? "请按新组合…" : (model.shortcutEnabled ? model.shortcutValue.title : "点击录入"))
                        .font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(Color.pine)
                        .padding(.horizontal, 14).frame(minWidth: 106, minHeight: 30)
                        .background(Color.pine.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.pine.opacity(model.recording ? 1 : 0.18)))
                }.buttonStyle(.plain).help("点击后按下要使用的快捷键")
                Button("恢复默认") { model.setShortcut(.standard) }.controlSize(.small)
                if model.shortcutEnabled {
                    if !model.shortcutReady { Button("重试") { model.setShortcut(model.shortcutValue) }.controlSize(.small) }
                    Button("关闭热键") { model.disableShortcut() }.controlSize(.small)
                } else { Button("启用") { model.setShortcut(model.shortcutValue) }.controlSize(.small) }
            }
            if !model.shortcutError.isEmpty { Text(model.shortcutError).font(.system(size: 12)).foregroundStyle(.orange) }
            else {
                Text(model.recording ? "按住修饰键，再按字母或数字。Esc 取消。" : "点击组合键修改。默认 Ctrl + V；不替换 ⌘ V。")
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
            Text("清理历史记录？").font(.system(size: 20, weight: .semibold))
            Text("将删除 \(model.count - (model.keepFavorites ? model.favoriteCount : 0)) 条记录，此操作无法撤销。\n不会删除原文件，也不会清空系统剪贴板。")
                .foregroundStyle(.secondary).multilineTextAlignment(.center).lineSpacing(5)
            Toggle("保留 \(model.favoriteCount) 条收藏", isOn: $model.keepFavorites).toggleStyle(.checkbox)
            HStack(spacing: 12) {
                Button("取消") { model.escape() }
                Button("确认删除", role: .destructive) { model.clear() }.disabled(model.keepFavorites && model.favoriteCount == model.count)
            }.controlSize(.large).padding(.top, 7)
        }
    }
}

struct Detail: View {
    @ObservedObject var model: Library
    let clip: Clip
    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "\(clip.payload.category.rawValue)预览") { model.escape() }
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
                                Text("仅预览前 16,000 字符，复制时保留全文。") .foregroundStyle(.secondary)
                            }
                        }.padding(15)
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .textBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 18)
            HStack(spacing: 12) {
                Tool(symbol: "trash", title: "删除记录  ⌘⌫") { model.remove(clip) }
                Tool(symbol: clip.favorite ? "star.fill" : "star", title: "切换收藏  ⌘P", color: clip.favorite ? .orange : .secondary) { model.favorite(clip) }
                Spacer()
                if model.pasteEnabled { Button("仅复制") { model.use(clip, copyOnly: true) }.buttonStyle(.plain) }
                Button("\(model.actionTitle)  ↩") { model.use(clip) }.buttonStyle(Primary())
            }.padding(.horizontal, 21).frame(height: 68)
        }
    }
}
