import AppKit
import SwiftUI

struct PrivacyOptions: View {
    @ObservedObject var model: Library
    @State private var choices: [String: String] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Toggle(isOn: $model.filterSensitive) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("敏感内容过滤")).fontWeight(.medium)
                    Text(L("跳过常见密钥、带标签的密码和验证码。不能保证全部识别。"))
                        .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.toggleStyle(.switch).controlSize(.small)
            HStack {
                Text(L("不记录这些应用")).fontWeight(.medium)
                Spacer()
                Menu(L("添加运行中的应用")) {
                    ForEach(choices.keys.sorted(), id: \.self) { id in
                        if model.exclusions[id] == nil {
                            Button(choices[id] ?? id) { model.exclusions[id] = choices[id] }
                        }
                    }
                }.fixedSize().controlSize(.small)
            }
            Text(L("根据复制时的前台应用判断；不删除已有记录。"))
                .font(.system(size: 12)).foregroundStyle(.secondary)
            ForEach(model.exclusions.keys.sorted(), id: \.self) { id in
                HStack {
                    Text(verbatim: model.exclusions[id] ?? id).lineLimit(1)
                    Text(verbatim: id).foregroundStyle(.secondary).font(.caption).lineLimit(1)
                    Spacer()
                    Button(L("移除")) { model.exclusions.removeValue(forKey: id) }.controlSize(.small)
                }
            }
        }.onAppear {
            var apps: [String: String] = [:]
            for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
                guard let id = app.bundleIdentifier?.lowercased(), id != Bundle.main.bundleIdentifier,
                      !Privacy.shouldSkip(types: [], bundle: id) else { continue }
                apps[id] = app.localizedName ?? id
            }
            choices = apps
        }
    }
}
