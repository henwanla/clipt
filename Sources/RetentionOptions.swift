import SwiftUI

struct RetentionOptions: View {
    @ObservedObject var model: Library
    @State private var count = ""
    @State private var days = ""
    private var rule: Retention? {
        guard let n = Int(count), let d = Int(days) else { return nil }
        return Retention(limit: n, days: d)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(L("最多保留"))
                TextField("200", text: $count).frame(width: 56).accessibilityLabel(L("最多保留"))
                Text(L("保存天数"))
                TextField("0", text: $days).frame(width: 56).accessibilityLabel(L("保存天数"))
                Spacer()
                if let rule {
                    let removed = model.previewRemoval(rule)
                    Button(removed > 0 ? L("应用并删除 %d 条", removed) : L("应用")) {
                        model.applyRetention(rule, expected: removed)
                    }.disabled(rule == model.retention).controlSize(.small).tint(removed > 0 ? .red : .pine)
                }
            }
            Text(rule == nil ? L("请输入 1–2000 条、0–3650 天的整数。") : L("天数填 0 表示不限。收藏不自动删除，但占用容量。"))
                .font(.caption).foregroundStyle(rule == nil ? Color.orange : .secondary)
        }.onAppear { count = String(model.retention.limit); days = String(model.retention.days) }
    }
}
