import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var accountManager: AccountManager
    @EnvironmentObject var discordRpc: DiscordRpcManager
    @EnvironmentObject var updateChecker: UpdateChecker
    @ObservedObject var webController: WebViewController
    @Environment(\.dismiss) private var dismiss

    @State private var newAccountName = ""
    @State private var showAddAccount = false
    @State private var showClearedAlert = false
    @State private var customURLDraft = ""

    private let limeAccent = Color(red: 132/255, green: 204/255, blue: 22/255)

    var body: some View {
        NavigationStack {
            Form {
                Section("Accounts (Isolated Sessions)") {
                    ForEach(accountManager.profiles) { profile in
                        Button {
                            accountManager.selectProfile(profile)
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: profile.id == accountManager.activeProfileID
                                      ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(profile.id == accountManager.activeProfileID ? limeAccent : .secondary)
                                Text(profile.displayName)
                                    .foregroundStyle(.primary)
                                Spacer()
                            }
                        }
                        .swipeActions(edge: .trailing) {
                            if accountManager.profiles.count > 1 {
                                Button(role: .destructive) {
                                    accountManager.deleteProfile(profile)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }

                    Button {
                        showAddAccount = true
                    } label: {
                        Label("Add Account Profile", systemImage: "plus.circle.fill")
                    }
                }

                Section("Mirror Domain") {
                    ForEach(ReAnimeMirror.allCases) { mirror in
                        Button {
                            settings.baseURL = mirror.rawValue
                        } label: {
                            HStack {
                                Text(mirror.label)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if settings.baseURL == mirror.rawValue {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(limeAccent)
                                }
                            }
                        }
                    }

                    HStack {
                        TextField("Custom Mirror URL (https://...)", text: $customURLDraft)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onAppear { customURLDraft = settings.baseURL }
                            .onSubmit {
                                settings.baseURL = customURLDraft
                            }
                        Button("Apply") {
                            settings.baseURL = customURLDraft
                        }
                        .foregroundStyle(limeAccent)
                    }
                }

                Section("Playback & Blocking") {
                    Toggle("Built-in Ad & Popup Blocker", isOn: $settings.adBlockEnabled)
                    Toggle("Player Gestures (Double-Tap Seek, 2x Hold)", isOn: $settings.playerGesturesEnabled)
                    Toggle("Show Bottom Navigation Bar", isOn: $settings.showBottomBar)
                }

                Section("Discord Rich Presence") {
                    Toggle("Enable Watching Status", isOn: $settings.discordRpcEnabled)
                        .onChange(of: settings.discordRpcEnabled) { _, enabled in
                            if enabled {
                                discordRpc.connect(token: settings.discordToken)
                            } else {
                                discordRpc.disconnect()
                            }
                        }

                    SecureField("Discord User Token", text: $settings.discordToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit {
                            if settings.discordRpcEnabled {
                                discordRpc.connect(token: settings.discordToken)
                            }
                        }

                    LabeledContent("Status", value: discordRpc.statusText)
                }

                Section("Privacy & Security") {
                    Toggle("Require Face ID / Passcode", isOn: $settings.appLockEnabled)
                }

                Section("Storage") {
                    Button(role: .destructive) {
                        Task {
                            await accountManager.clearCacheForActiveProfile()
                            webController.reload()
                            showClearedAlert = true
                        }
                    } label: {
                        Label("Clear Cache for \(accountManager.activeProfile.name)", systemImage: "trash")
                    }
                }

                Section("Updates") {
                    TextField("GitHub Repo (owner/repo)", text: $settings.githubRepo)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField("GitHub Token (optional, for private repo)", text: $settings.githubToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    if updateChecker.updateAvailable {
                        Button {
                            updateChecker.triggerInstall()
                        } label: {
                            Label("Install Update v\(updateChecker.latestVersion ?? "")", systemImage: "arrow.down.circle.fill")
                                .foregroundStyle(limeAccent)
                        }
                    }

                    Button {
                        Task {
                            await updateChecker.checkForUpdates(repo: settings.githubRepo, token: settings.githubToken)
                        }
                    } label: {
                        HStack {
                            Label("Check for Updates", systemImage: "arrow.triangle.2.circlepath")
                            Spacer()
                            if updateChecker.isChecking {
                                ProgressView()
                            }
                        }
                    }

                    if let status = updateChecker.statusMessage {
                        Text(status)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("About") {
                    LabeledContent("Version", value: updateChecker.currentVersion)
                    LabeledContent("License", value: "GPL-3.0 Open Source")
                }
            }
            .navigationTitle("Re:ANIME Settings")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("New Account Profile", isPresented: $showAddAccount) {
                TextField("Profile name (e.g. Alt)", text: $newAccountName)
                Button("Add") {
                    accountManager.addProfile(name: newAccountName)
                    newAccountName = ""
                }
                Button("Cancel", role: .cancel) {
                    newAccountName = ""
                }
            } message: {
                Text("Each profile keeps its own isolated cookies and login session.")
            }
            .alert("Cache Cleared", isPresented: $showClearedAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Cookies and cached data for the active account have been cleared.")
            }
        }
    }
}
