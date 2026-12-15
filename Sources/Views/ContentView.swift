import SwiftUI

private enum AppTab: String, CaseIterable, Identifiable {
    case home
    case search
    case watchlist
    case schedule
    case settings

    var id: String { rawValue }

    var label: String {
        switch self {
        case .home: return "Home"
        case .search: return "Search"
        case .watchlist: return "Watchlist"
        case .schedule: return "Schedule"
        case .settings: return "Settings"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .watchlist: return "bookmark.fill"
        case .schedule: return "calendar"
        case .settings: return "slider.horizontal.3"
        }
    }

    var path: String? {
        switch self {
        case .home: return "/home"
        case .search: return "/search"
        case .watchlist: return "/watchlist"
        case .schedule: return "/schedule"
        case .settings: return nil
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var accountManager: AccountManager
    @EnvironmentObject var discordRpc: DiscordRpcManager
    @EnvironmentObject var updateChecker: UpdateChecker
    @StateObject private var webController = WebViewController()
    @State private var activeTab: AppTab = .home
    @State private var isWatchingEpisode = false
    @State private var showSettings = false

    private let limeAccent = Color(red: 132/255, green: 204/255, blue: 22/255)
    private let oledBackground = Color(red: 8/255, green: 9/255, blue: 13/255)
    private let dockSurface = Color(red: 17/255, green: 19/255, blue: 27/255)

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                if updateChecker.updateAvailable {
                    Button {
                        updateChecker.triggerInstall()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.down.circle.fill")
                            Text("Update v\(updateChecker.latestVersion ?? "") Available — Tap to Install")
                                .font(.footnote.bold())
                        }
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(limeAccent)
                    }
                }

                if webController.isLoading && webController.estimatedProgress < 1.0 {
                    ProgressView(value: webController.estimatedProgress)
                        .progressViewStyle(.linear)
                        .tint(limeAccent)
                }

                ReAnimeWebView(
                    url: settings.resolvedURL,
                    accountID: accountManager.activeProfileID,
                    adBlockEnabled: settings.adBlockEnabled,
                    gesturesEnabled: settings.playerGesturesEnabled,
                    controller: webController,
                    onAccountDetected: { username, avatarURL in
                        accountManager.updateActiveProfileIdentity(username: username, avatarURL: avatarURL)
                    },
                    onWatchStateChanged: { watching, title, episode in
                        isWatchingEpisode = watching
                        if settings.discordRpcEnabled {
                            discordRpc.updateWatchState(watching: watching, title: title, episode: episode)
                        }
                    }
                )
                .id("\(accountManager.activeProfileID.uuidString)-\(settings.baseURL)-\(settings.adBlockEnabled)-\(settings.playerGesturesEnabled)")
                .ignoresSafeArea(.container, edges: .bottom)
            }

            if settings.showBottomBar {
                VStack(spacing: 10) {
                    if isWatchingEpisode {
                        HStack {
                            Spacer()
                            Button {
                                webController.requestPictureInPicture()
                            } label: {
                                Label("PiP", systemImage: "pip.enter")
                                    .font(.caption.bold())
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(limeAccent)
                                    .clipShape(Capsule())
                                    .shadow(color: .black.opacity(0.45), radius: 8, y: 4)
                            }
                            .padding(.trailing, 18)
                        }
                    }

                    nativeTabBar
                }
            }
        }
        .background(oledBackground.ignoresSafeArea())
        .tint(limeAccent)
        .sheet(isPresented: $showSettings) {
            SettingsView(webController: webController)
                .environmentObject(settings)
                .environmentObject(accountManager)
                .environmentObject(discordRpc)
                .environmentObject(updateChecker)
                .tint(limeAccent)
        }
        .alert("Update v\(updateChecker.latestVersion ?? "") Available", isPresented: $updateChecker.showUpdatePopup) {
            Button("Update Now") {
                updateChecker.triggerInstall()
            }
            Button("Later", role: .cancel) {}
        } message: {
            Text("A new version of Re:ANIME Companion is ready to install.")
        }
    }

    private var nativeTabBar: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = activeTab == tab && tab != .settings
                Button {
                    if let path = tab.path {
                        activeTab = tab
                        let target = settings.originURL.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + path
                        webController.load(urlString: target)
                    } else {
                        showSettings = true
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                        Text(tab.label)
                            .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                    }
                    .foregroundStyle(isSelected ? limeAccent : Color.white.opacity(0.6))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(dockSurface.opacity(0.94))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.55), radius: 16, y: 6)
        )
        .padding(.horizontal, 14)
        .padding(.bottom, 6)
    }
}
