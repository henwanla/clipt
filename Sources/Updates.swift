import Sparkle
import SwiftUI

// Start once after the menu bar application finishes launching, even if Settings
// is never opened. Sparkle owns the persisted opt-in and update scheduling.
@MainActor
final class Updates: ObservableObject {
    static let shared = Updates()
    private let controller = SPUStandardUpdaterController(startingUpdater: false,
                                                         updaterDelegate: nil, userDriverDelegate: nil)
    @Published private(set) var automatic = false
    @Published private(set) var available = false

    private init() {}

    func start() {
        controller.startUpdater()
        let updater = controller.updater
        updater.publisher(for: \.automaticallyChecksForUpdates).assign(to: &$automatic)
        updater.publisher(for: \.canCheckForUpdates).assign(to: &$available)
    }

    func setAutomatic(_ enabled: Bool) { controller.updater.automaticallyChecksForUpdates = enabled }
    func check() { if available { controller.checkForUpdates(nil) } }
}

struct UpdateOptions: View {
    @ObservedObject private var updates = Updates.shared
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L("拾贴") + " " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""))
                    .fontWeight(.medium)
                Spacer()
                Button(L("检查更新…")) { close(); updates.check() }
                    .controlSize(.small).disabled(!updates.available)
            }
            Toggle(isOn: Binding(get: { updates.automatic }, set: updates.setAutomatic)) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("自动检查更新")).fontWeight(.medium)
                    Text(L("每天向 GitHub 检查一次。安装前会征求你的同意，不上传剪贴板内容。"))
                        .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.toggleStyle(.switch).controlSize(.small)
        }
    }
}
