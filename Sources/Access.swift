import Foundation

enum AccessGuide: Equatable { case clipboard, keychain, accessibility, login, imageFile(UUID) }

// NSPasteboardAccessBehavior values. A single explicit approval is NOT a
// standing grant: stop after one read if macOS still has the app set to Ask.
enum ClipboardAccess: Int {
    case systemDefault = 0, ask = 1, allow = 2, deny = 3

    func mayRead(confirmed: Bool) -> Bool {
        switch self {
        case .allow: return true
        case .ask, .systemDefault: return confirmed
        case .deny: return false
        }
    }
}

struct LaunchPlan {
    enum Step: Equatable { case welcome, session, silentUnlock, explainKeychain }
    let alreadyExplained: Bool
    let persist: Bool
    let justConfirmed: Bool
    var step: Step {
        guard alreadyExplained else { return .welcome }
        guard persist else { return .session }
        return justConfirmed ? .explainKeychain : .silentUnlock
    }
}
