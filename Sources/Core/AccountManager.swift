import Foundation
import WebKit

struct AccountProfile: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var detectedUsername: String?
    var avatarURL: String?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        detectedUsername: String? = nil,
        avatarURL: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.detectedUsername = detectedUsername
        self.avatarURL = avatarURL
        self.createdAt = createdAt
    }

    var displayName: String {
        if let username = detectedUsername, !username.isEmpty {
            return "\(name) (@\(username))"
        }
        return name
    }
}

/// Manages isolated Re:ANIME account sessions via iOS 17+ WKWebsiteDataStore(forIdentifier:).
@MainActor
final class AccountManager: ObservableObject {
    private let profilesKey = "reanime.accounts.profiles.v1"
    private let activeIDKey = "reanime.accounts.activeID.v1"

    @Published var profiles: [AccountProfile] = []
    @Published var activeProfileID: UUID

    var activeProfile: AccountProfile {
        profiles.first(where: { $0.id == activeProfileID }) ?? profiles[0]
    }

    init() {
        let loadedProfiles: [AccountProfile]
        if let data = UserDefaults.standard.data(forKey: profilesKey),
           let decoded = try? JSONDecoder().decode([AccountProfile].self, from: data),
           !decoded.isEmpty {
            loadedProfiles = decoded
        } else {
            loadedProfiles = [AccountProfile(name: "Main Account")]
        }

        let initialActiveID: UUID
        if let savedID = UserDefaults.standard.string(forKey: activeIDKey),
           let uuid = UUID(uuidString: savedID),
           loadedProfiles.contains(where: { $0.id == uuid }) {
            initialActiveID = uuid
        } else {
            initialActiveID = loadedProfiles[0].id
        }

        self.profiles = loadedProfiles
        self.activeProfileID = initialActiveID
        persist()
    }

    func addProfile(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let profile = AccountProfile(name: trimmed)
        profiles.append(profile)
        activeProfileID = profile.id
        persist()
    }

    func selectProfile(_ profile: AccountProfile) {
        activeProfileID = profile.id
        persist()
    }

    func updateActiveProfileIdentity(username: String?, avatarURL: String?) {
        guard let idx = profiles.firstIndex(where: { $0.id == activeProfileID }) else { return }
        if profiles[idx].detectedUsername != username || profiles[idx].avatarURL != avatarURL {
            profiles[idx].detectedUsername = username
            profiles[idx].avatarURL = avatarURL
            persist()
        }
    }

    func deleteProfile(_ profile: AccountProfile) {
        guard profiles.count > 1 else { return }
        profiles.removeAll { $0.id == profile.id }
        if activeProfileID == profile.id {
            activeProfileID = profiles[0].id
        }
        persist()

        // Wipe isolated cookies/storage for the removed profile
        WKWebsiteDataStore.remove(forIdentifier: profile.id) { error in
            if let error {
                print("[AccountManager] Failed to remove data store: \(error.localizedDescription)")
            }
        }
    }

    func clearCacheForActiveProfile() async {
        let store = WKWebsiteDataStore(forIdentifier: activeProfileID)
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        await store.removeData(ofTypes: types, modifiedSince: .distantPast)
    }

    private func persist() {
        if let encoded = try? JSONEncoder().encode(profiles) {
            UserDefaults.standard.set(encoded, forKey: profilesKey)
        }
        UserDefaults.standard.set(activeProfileID.uuidString, forKey: activeIDKey)
    }
}
