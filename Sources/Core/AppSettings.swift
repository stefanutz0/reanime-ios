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
    private static let legacyDiscordTokenKey = "reanime.discordToken"
    private static let keychainDiscordAccount = "discord.user.token"
    private static let keychainGitHubAccount = "github.pat.token"

    @AppStorage("reanime.baseURL") var baseURL: String = ReAnimeMirror.primary.rawValue
    @AppStorage("reanime.adBlockEnabled") var adBlockEnabled: Bool = true
    @AppStorage("reanime.appLockEnabled") var appLockEnabled: Bool = false
    @AppStorage("reanime.showBottomBar") var showBottomBar: Bool = true
    @AppStorage("reanime.playerGesturesEnabled") var playerGesturesEnabled: Bool = true
    @AppStorage("reanime.discordRpcEnabled") var discordRpcEnabled: Bool = false
    @AppStorage("reanime.githubRepo") var githubRepo: String = "stefanutz0/reanime-ios"

    @Published var discordToken: String {
        didSet {
            KeychainHelper.save(discordToken, account: Self.keychainDiscordAccount)
        }
    }

    @Published var githubToken: String {
        didSet {
            KeychainHelper.save(githubToken, account: Self.keychainGitHubAccount)
        }
    }

    init() {
        // Migrate any legacy plaintext UserDefaults token into Keychain and wipe it
        if let legacy = UserDefaults.standard.string(forKey: Self.legacyDiscordTokenKey), !legacy.isEmpty {
            KeychainHelper.save(legacy, account: Self.keychainDiscordAccount)
            UserDefaults.standard.removeObject(forKey: Self.legacyDiscordTokenKey)
            self.discordToken = legacy
        } else {
            self.discordToken = KeychainHelper.read(account: Self.keychainDiscordAccount)
        }
        self.githubToken = KeychainHelper.read(account: Self.keychainGitHubAccount)
    }

    /// Enforces https:// and a valid host, and defaults root domain to /home
    /// so the app opens straight into the anime catalog instead of the landing page.
    var resolvedURL: URL {
        let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed),
           url.scheme?.lowercased() == "https",
           let host = url.host, !host.isEmpty {
            if url.path.isEmpty || url.path == "/" {
                return url.appendingPathComponent("home")
            }
            return url
        }
        return URL(string: ReAnimeMirror.primary.rawValue + "/home")!
    }

    var originURL: URL {
        let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed),
           url.scheme?.lowercased() == "https",
           let host = url.host, !host.isEmpty {
            return url
        }
        return URL(string: ReAnimeMirror.primary.rawValue)!
    }
}
