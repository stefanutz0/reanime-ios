import SwiftUI

enum ReAnimeMirror: String, CaseIterable, Identifiable {
    case primary = "https://reanime.to"
    case secondary = "https://reanime.cz"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .primary: return "reanime.to (Default)"
        case .secondary: return "reanime.cz (Mirror)"
        }
    }
}

final class AppSettings: ObservableObject {
    @AppStorage("reanime.baseURL") var baseURL: String = ReAnimeMirror.primary.rawValue
    @AppStorage("reanime.adBlockEnabled") var adBlockEnabled: Bool = true
    @AppStorage("reanime.appLockEnabled") var appLockEnabled: Bool = false
    @AppStorage("reanime.showBottomBar") var showBottomBar: Bool = true
    @AppStorage("reanime.playerGesturesEnabled") var playerGesturesEnabled: Bool = true
    @AppStorage("reanime.discordRpcEnabled") var discordRpcEnabled: Bool = false
    @AppStorage("reanime.discordToken") var discordToken: String = ""
    @AppStorage("reanime.githubRepo") var githubRepo: String = "stefanutz0/reanime-ios"

    var resolvedURL: URL {
        URL(string: baseURL.trimmingCharacters(in: .whitespacesAndNewlines))
            ?? URL(string: ReAnimeMirror.primary.rawValue)!
    }
}
