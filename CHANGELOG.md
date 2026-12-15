# Changelog

All notable changes to **Re:ANIME Companion (iOS)** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [0.4.0] - 2026-12-15
### UI Overhaul
- **Native Floating Tab Bar**: Replaced the browser-style `< > ↻` bottom bar with a sleek floating OLED glass tab dock (`Home`, `Search`, `Watchlist`, `Schedule`, `Settings`) with neon lime (`#84cc16`) active state.
- **Direct `/home` Launch**: Opens straight into the Re:ANIME anime catalog instead of the landing page.
- **Contextual Floating PiP Pill**: Shows a clean lime `PiP` pill only when actively watching an episode (`/watch/<slug>`).
- **Unified Lime Tint**: Applied neon lime (`#84cc16`) tint across Settings and sheets instead of default iOS blue.

## [0.3.0] - 2026-12-15
### Security
- **iOS Keychain Storage (`KeychainHelper.swift`)**: Moved `discordToken` out of plaintext `UserDefaults` into encrypted iOS Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`) with automatic legacy migration.
- **Origin-Validated JS Bridge**: Restricted `reanimeBridge` (`WKScriptMessageHandler`) to `isMainFrame` and trusted Re:ANIME hosts (`reanime.to`, `reanime.cz`, active mirror).
- **HTTPS Scheme Enforcement**: Validated custom mirror URLs and GitHub Release download URLs to `https://` only, and validated `owner/repo` format in `UpdateChecker`.
- **Tightened ATS**: Switched `NSAllowsArbitraryLoads` to `NSAllowsArbitraryLoadsInWebContent` so native `URLSession` calls strictly enforce TLS.
- **App Switcher Privacy Blur**: Blurs the app immediately on `.inactive` (before iOS captures the App Switcher snapshot) and guards against duplicate Face ID prompts.
- **GitHub Actions Permissions**: Added explicit `permissions: contents: write` to `.github/workflows/build-ipa.yml` for reliable Release publishing.

### Reliability & UX
- **Discord RPC Crash Fix & Auto-Reconnect**: Fixed `JSONSerialization` crash when `lastSequence` is `nil` (`NSNull()`), added exponential-backoff auto-reconnect (`op: 7`/`op: 9`), and clean background/foreground lifecycle handling.
- **WebView Crash Recovery**: Implemented `webViewWebContentProcessDidTerminate` to auto-reload on iOS memory-pressure kills, plus proper KVO cleanup and pull-to-refresh completion.
- **AdBlocker Rule Cache**: Uses `lookUpContentRuleList` + in-memory cache so rules attach immediately without recompiling on every launch.
- **1024×1024 iOS App Icon**: Added `Resources/Assets.xcassets/AppIcon.appiconset` with custom OLED-dark + neon-lime icon.
- **Settings Polish**: Fixed custom mirror typing bug (draft state + Apply button), synced version label dynamically, and matched `LockScreenView` to the OLED + lime theme.

## [0.2.0] - 2026-12-15

### Added
- **Mirror Switcher**: One-tap switching between `reanime.to` (default) and `reanime.cz` (mirror) in Settings, plus custom domain override support.
- **Player Gestures (`ReAnimePlayerScript.swift`)**:
  - Double-tap left/right on the ArtPlayer (`flixcloud.cc`) video area to seek ±10 seconds.
  - Press-and-hold on the player for temporary 2x playback speed.
  - Inline & Picture-in-Picture (`playsinline`, `webkit-playsinline`) attribute enforcement across dynamically loaded `<video>` elements.
  - Watchlist pagination `history.replaceState` → `history.pushState` patch for reliable back-swipe navigation.
  - Auto-detection of logged-in account identity via `/api/v1/user/ws-ticket` to label isolated profiles automatically.
- **AdBlocker v2 (`AdBlocker.swift`)**: Upgraded `WKContentRuleList` (`com.reanime.companion.adblock.v2`) with expanded ad/tracker/pop-under blocking while explicitly exempting Re:ANIME mirrors (`reanime.to`, `reanime.cz`), `flixcloud.cc` player streams, Cloudflare challenges, AniList, and essential font/JS CDNs.
- **Discord Rich Presence (`DiscordRpcManager.swift`)**: Lightweight native Swift Discord Gateway v10 WebSocket client (`wss://gateway.discord.gg/?v=10&encoding=json`) that broadcasts live "Watching" status with anime title and episode number reported from the WebView bridge.
- **In-App Update Checker (`UpdateChecker.swift`)**: Checks GitHub Releases (`releases/latest`) on launch and from Settings, displaying an interactive lime-green banner when a newer `.ipa` is available and launching **SideStore**, **AltStore**, **TrollStore** (`apple-magnifier://`), or Safari fallback with one tap.

### Changed
- Bumped `MARKETING_VERSION` to `0.2.0` (`CURRENT_PROJECT_VERSION: 2`) in `project.yml`.
- Updated `Info.plist` `LSApplicationQueriesSchemes` to support `sidestore`, `altstore`, and `apple-magnifier` deep-link updates.

---

## [0.1.0] - 2026-12-15

### Added
- **Phase 1 MVP** native SwiftUI + `WKWebView` iOS 17+ companion app for Re:ANIME.
- **OLED Dark Theme**: Deep obsidian background (`#08090D`) with signature Re:ANIME lime accent (`#84CC16`), pull-to-refresh, swipe back/forward navigation, and linear loading progress bar.
- **Native Picture-in-Picture (PiP) & Background Audio (`AudioSessionManager.swift`)**: Configured `AVAudioSession` (`.playback` / `.moviePlayback`) with `UIBackgroundModes: audio` and one-tap PiP toolbar button.
- **Multi-Account Switcher (`AccountManager.swift`)**: Isolated cookie/session profiles powered by iOS 17+ `WKWebsiteDataStore(forIdentifier:)`.
- **Biometric / Passcode App Lock (`AppLockManager.swift`, `LockScreenView.swift`)**: Face ID / Touch ID authentication with automatic privacy blur when the app enters the background.
- **XcodeGen + GitHub Actions CI/CD (`project.yml`, `.github/workflows/build-ipa.yml`)**: Automated `macos-15` unsigned `.ipa` build pipeline and tag-triggered GitHub Releases.
