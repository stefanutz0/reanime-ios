import SwiftUI
import UIKit

struct GitHubRelease: Decodable {
    let tag_name: String
    let html_url: String
    let body: String?
    let assets: [Asset]

    struct Asset: Decodable {
        let name: String
        let browser_download_url: String
    }
}

/// Checks GitHub Releases for a newer `.ipa` and opens SideStore / AltStore / TrollStore
/// (or Safari fallback) with one tap.
@MainActor
final class UpdateChecker: ObservableObject {
    @Published var updateAvailable = false
    @Published var latestVersion: String?
    @Published var releaseNotes: String?
    @Published var ipaDownloadURL: URL?
    @Published var releasePageURL: URL?
    @Published var isChecking = false
    @Published var statusMessage: String?

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }

    func checkForUpdates(repo: String) async {
        let trimmedRepo = repo.trimmingCharacters(in: .whitespacesAndNewlines)
        let repoPattern = #"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$"#
        guard trimmedRepo.range(of: repoPattern, options: .regularExpression) != nil,
              let url = URL(string: "https://api.github.com/repos/\(trimmedRepo)/releases/latest") else {
            statusMessage = "Invalid GitHub repo format (use owner/repo)."
            return
        }

        isChecking = true
        defer { isChecking = false }

        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("ReAnime-iOS", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                statusMessage = "No releases found yet."
                return
            }

            let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
            let remoteVersion = release.tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
            self.latestVersion = remoteVersion
            self.releaseNotes = release.body
            self.releasePageURL = URL(string: release.html_url).flatMap { $0.scheme?.lowercased() == "https" ? $0 : nil }
            self.ipaDownloadURL = release.assets
                .first(where: { $0.name.lowercased().hasSuffix(".ipa") })
                .flatMap { URL(string: $0.browser_download_url) }
                .flatMap { $0.scheme?.lowercased() == "https" ? $0 : nil }

            if isVersion(remoteVersion, newerThan: currentVersion) {
                self.updateAvailable = true
                self.statusMessage = "Update v\(remoteVersion) available"
            } else {
                self.updateAvailable = false
                self.statusMessage = "You're up to date (v\(currentVersion))"
            }
        } catch {
            statusMessage = "Could not check for updates."
        }
    }

    /// Opens the `.ipa` directly in SideStore, AltStore, or TrollStore if installed;
    /// otherwise opens the download/release URL in Safari (for LiveContainer / manual install).
    func triggerInstall() {
        guard let ipaURL = ipaDownloadURL else {
            if let pageURL = releasePageURL {
                UIApplication.shared.open(pageURL)
            }
            return
        }

        let encoded = ipaURL.absoluteString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ipaURL.absoluteString
        let schemes = [
            "sidestore://install?url=\(encoded)",
            "altstore://install?url=\(encoded)",
            "apple-magnifier://install?url=\(encoded)"
        ]

        for candidate in schemes {
            if let url = URL(string: candidate), UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url)
                return
            }
        }

        // Fallback to Safari download (for LiveContainer or manual sideloading)
        UIApplication.shared.open(ipaURL)
    }

    private func isVersion(_ remote: String, newerThan local: String) -> Bool {
        let rParts = remote.split(separator: ".").compactMap { Int($0) }
        let lParts = local.split(separator: ".").compactMap { Int($0) }
        let count = max(rParts.count, lParts.count)
        for i in 0..<count {
            let r = i < rParts.count ? rParts[i] : 0
            let l = i < lParts.count ? lParts[i] : 0
            if r != l { return r > l }
        }
        return false
    }
}
