import SwiftUI

struct StorageUsage: View {
    @ObservedObject var model: Library
    @State private var cached = 0
    private func size(_ bytes: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .binary)
    }
    var body: some View {
        let used = model.payloadBytes
        let budget = model.retention.byteBudget
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(L("历史内容 %@ / %d MiB", size(used), model.retention.budgetMiB))
                Spacer()
                if model.encrypted { Text(L("加密文件 %@", size(model.diskBytes))) }
            }
            ProgressView(value: Double(min(used, budget)), total: Double(budget))
            if used > budget { Text(L("收藏超过容量上限，移除部分收藏后才能新增记录。")).foregroundStyle(.orange) }
            HStack {
                Text(L("缩略图缓存 %@ · 关闭面板时释放", size(cached)))
                Spacer()
                Button(L("释放缓存")) {
                    Task { await Thumbnails.shared.clear(); cached = 0 }
                }.controlSize(.small).disabled(cached == 0)
            }
        }.font(.caption).foregroundStyle(.secondary).task { cached = await Thumbnails.shared.bytes }
    }
}

struct RetentionOptions: View {
    @ObservedObject var model: Library
    @State private var count = ""
    @State private var days = ""
    @State private var budget = 64
    private var rule: Retention? {
        guard let n = Int(count), let d = Int(days) else { return nil }
        return Retention(limit: n, days: d, budgetMiB: budget)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L("最多保留"))
                TextField("200", text: $count).frame(width: 56).accessibilityLabel(L("最多保留"))
                Spacer()
                Text(L("保存天数"))
                TextField("0", text: $days).frame(width: 56).accessibilityLabel(L("保存天数"))
            }
            HStack {
                Picker(L("历史容量"), selection: $budget) {
                    ForEach([16,32,64], id: \.self) { part in Text("\(part) MiB").tag(part) }
                }.frame(maxWidth: 212)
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
        }.onAppear {
            count = String(model.retention.limit); days = String(model.retention.days); budget = model.retention.budgetMiB
        }
    }
}
