import SwiftUI

struct ContentView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var accountManager: AccountManager
    @EnvironmentObject var discordRpc: DiscordRpcManager
    @EnvironmentObject var updateChecker: UpdateChecker
    @StateObject private var webController = WebViewController()
    @State private var showSettings = false

    private let limeAccent = Color(red: 132/255, green: 204/255, blue: 22/255)
    private let oledBackground = Color(red: 8/255, green: 9/255, blue: 13/255)

    var body: some View {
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
                    if settings.discordRpcEnabled {
                        discordRpc.updateWatchState(watching: watching, title: title, episode: episode)
                    }
                }
            )
            .id("\(accountManager.activeProfileID.uuidString)-\(settings.baseURL)-\(settings.adBlockEnabled)-\(settings.playerGesturesEnabled)")
            .ignoresSafeArea(.container, edges: settings.showBottomBar ? [] : .bottom)

            if settings.showBottomBar {
                bottomToolbar
            }
        }
        .background(oledBackground.ignoresSafeArea())
        .sheet(isPresented: $showSettings) {
            SettingsView(webController: webController)
                .environmentObject(settings)
                .environmentObject(accountManager)
                .environmentObject(discordRpc)
                .environmentObject(updateChecker)
        }
    }

    private var bottomToolbar: some View {
        HStack(spacing: 20) {
            Button(action: { webController.goBack() }) {
                Image(systemName: "chevron.left")
            }
            .disabled(!webController.canGoBack)

            Button(action: { webController.goForward() }) {
                Image(systemName: "chevron.right")
            }
            .disabled(!webController.canGoForward)

            Spacer()

            Button(action: { webController.load(urlString: settings.resolvedURL.absoluteString) }) {
                Image(systemName: "house.fill")
            }

            Button(action: { webController.requestPictureInPicture() }) {
                Image(systemName: "pip.enter")
            }
            .accessibilityLabel("Picture in Picture")

            Button(action: { webController.reload() }) {
                Image(systemName: "arrow.clockwise")
            }

            Spacer()

            Button(action: { showSettings = true }) {
                HStack(spacing: 4) {
                    Image(systemName: "person.crop.circle")
                    Image(systemName: "gearshape.fill")
                }
                .foregroundStyle(limeAccent)
            }
        }
        .font(.system(size: 17, weight: .medium))
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }
}
