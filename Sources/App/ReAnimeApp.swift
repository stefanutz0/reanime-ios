import SwiftUI

@main
struct ReAnimeApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var accountManager = AccountManager()
    @StateObject private var lockManager = AppLockManager()
    @StateObject private var discordRpc = DiscordRpcManager()
    @StateObject private var updateChecker = UpdateChecker()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        AudioSessionManager.shared.configureForPlayback()
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                ContentView()
                    .environmentObject(settings)
                    .environmentObject(accountManager)
                    .environmentObject(lockManager)
                    .environmentObject(discordRpc)
                    .environmentObject(updateChecker)
                    .blur(radius: (!lockManager.isUnlocked || (settings.appLockEnabled && scenePhase != .active)) ? 18 : 0)

                if !lockManager.isUnlocked {
                    LockScreenView()
                        .environmentObject(lockManager)
                        .transition(.opacity)
                }
            }
            .preferredColorScheme(.dark)
            .onAppear {
                if settings.appLockEnabled {
                    lockManager.isUnlocked = false
                    lockManager.authenticate()
                }
                if settings.discordRpcEnabled {
                    discordRpc.connect(token: settings.discordToken)
                }
                Task {
                    await updateChecker.checkForUpdates(repo: settings.githubRepo, token: settings.githubToken)
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .background {
                    lockManager.lockIfNeeded(enabled: settings.appLockEnabled)
                    discordRpc.disconnect()
                } else if newPhase == .active {
                    if !lockManager.isUnlocked {
                        lockManager.authenticate()
                    }
                    if settings.discordRpcEnabled {
                        discordRpc.connect(token: settings.discordToken)
                    }
                }
            }
        }
    }
}
