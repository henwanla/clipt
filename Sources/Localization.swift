import Foundation

// Keys use the original Chinese labels. A loose CLI/test binary has no .lproj folders.
func L(_ key: String, _ values: CVarArg...) -> String {
    let format = Bundle.main.localizedString(forKey: key, value: key, table: nil)
    return values.isEmpty ? format : String(format: format, locale: Locale.current, arguments: values)
}
