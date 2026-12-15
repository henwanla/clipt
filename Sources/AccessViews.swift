import SwiftUI

struct LanguagePicker: View {
    @ObservedObject var model: Library
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "globe").foregroundStyle(Color.pine)
            Text(L("界面语言")).fontWeight(.medium)
            Spacer()
            Picker(L("界面语言"), selection: $model.language) {
                ForEach(AppLanguage.allCases, id: \.self) { choice in Text(verbatim: choice.label).tag(choice) }
            }.labelsHidden().frame(width: 175).accessibilityIdentifier("interface-language")
        }
    }
}

struct AccessExplanation: View {
    @ObservedObject var model: Library
    let guide: AccessGuide
    private var symbol: String {
        switch guide {
        case .clipboard: return "doc.on.clipboard"
        case .keychain: return "lock.shield"
        case .accessibility: return "hand.raised.fill"
        case .imageFile: return "text.viewfinder"
        case .login: return "power"
        }
    }
    private var title: String {
        switch guide {
        case .clipboard: return L("允许读取新复制的内容？")
        case .keychain: return L("使用钥匙串解锁加密历史？")
        case .accessibility: return L("允许拾贴代你粘贴？")
        case .imageFile: return L("读取图片文件并识别文字？")
        case .login: return L("登录后自动打开拾贴？")
        }
    }
    private var explanation: String {
        switch guide {
        case .clipboard: return L("拾贴需要读取新复制的内容才能记录和搜索。系统可能在下次复制时询问。若选择每次询问，拾贴会在一次读取后暂停，避免反复弹窗。")
        case .keychain: return L("历史加密保存在这台 Mac 上。钥匙串只存放解密密钥。更新应用后，macOS 可能要求输入登录密码，请只在系统窗口中输入。")
        case .accessibility: return L("仅在你选中记录后，拾贴才通过辅助功能向原应用发送 ⌘ V。不需要屏幕录制或输入监控权限。")
        case .imageFile: return L("你复制的是文件路径。确认后将读取这一个文件进行本机识别，macOS 可能询问文件夹访问权限。")
        case .login: return L("以后登录 Mac 时，拾贴会在菜单栏启动，并沿用你的记录与暂停设置。系统可能要求确认登录项。")
        }
    }
    private var fallback: String {
        switch guide {
        case .clipboard: return L("如需连续记录，在系统设置中搜索「粘贴」，将拾贴改为始终允许。暂停时仍可使用已有记录。")
        case .keychain: return L("选「仅本次使用内存」不会读取或删除旧历史。新内容在退出时清空。")
        case .accessibility: return L("不授权也能搜索和复制。选中记录后自己按 ⌘ V 即可。")
        case .imageFile: return L("取消不会读取文件。识别结果和图片内容不会另存到历史。")
        case .login: return L("不开启也可以随时手动打开拾贴。")
        }
    }
    private var button: String {
        switch guide {
        case .clipboard: return model.isAccessDenied ? L("重新检查") : L("继续记录")
        case .keychain: return L("继续并解锁")
        case .accessibility: return model.hasPermission ? L("启用") : L("去授权")
        case .imageFile: return L("识别文字")
        case .login: return L("启用")
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Image(systemName: symbol).font(.system(size: 28)).foregroundStyle(Color.pine)
            Text(title).font(.system(size: 21, weight: .semibold))
            if case .imageFile(let id) = guide, let item = model.selected, id == item.id,
               let file = item.payload.imageFile {
                Text(verbatim: file.path).lineLimit(2).truncationMode(.middle).font(.caption.monospaced())
            }
            Text(explanation).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
            Text(fallback).lineSpacing(4).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                .padding(13).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.pine.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
            HStack {
                Button(guide == .keychain ? L("仅本次使用内存") : L("取消")) { model.cancelPermission(guide) }
                Spacer()
                Button(button) { model.confirmPermission(guide) }.buttonStyle(Primary())
                    .accessibilityIdentifier("permission-confirm")
            }.controlSize(.large).padding(.top, 6)
        }.frame(maxWidth: 430).padding(20)
    }
}
