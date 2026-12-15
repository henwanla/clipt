import Foundation

enum AppLanguage: String, CaseIterable {
    case system, simplified = "zh-Hans", traditional = "zh-Hant", english = "en", japanese = "ja"
    static let preference = "interfaceLanguage"
    static var saved: Self { Self(rawValue: UserDefaults.standard.string(forKey: preference) ?? "") ?? .system }
    var label: String {
        switch self {
        case .system: return L("跟随系统")
        case .simplified: return "简体中文"
        case .traditional: return "繁體中文"
        case .english: return "English"
        case .japanese: return "日本語"
        }
    }
    var locale: Locale { self == .system ? .autoupdatingCurrent : Locale(identifier: rawValue) }
    func bundle(in root: Bundle) -> Bundle {
        guard self != .system, let path = root.path(forResource: rawValue, ofType: "lproj"),
              let localized = Bundle(path: path) else { return root }
        return localized
    }
}

// Search and archive work also use L(). Switch the bundle and locale together,
// without rewriting AppleLanguages or changing the language of other apps.
final class Translations: @unchecked Sendable {
    static let shared = Translations()
    private let lock = NSLock()
    private var current = (AppLanguage.saved.bundle(in: .main), AppLanguage.saved.locale)
    func select(_ language: AppLanguage, in root: Bundle = .main) {
        let next = (language.bundle(in: root), language.locale)
        lock.withLock { current = next }
    }
    func lookup(_ key: String, _ values: [CVarArg]) -> String {
        let (bundle, locale) = lock.withLock { current }
        let format = bundle.localizedString(forKey: key, value: key, table: nil)
        return values.isEmpty ? format : String(format: format, locale: locale, arguments: values)
    }
}

func L(_ key: String, _ values: CVarArg...) -> String { Translations.shared.lookup(key, values) }
