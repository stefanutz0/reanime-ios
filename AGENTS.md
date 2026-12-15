# Re:ANIME Companion (iOS) — Technical Documentation & Agent Guide

> **MANDATORY AGENT INSTRUCTION**: This document (`AGENTS.md`) and the project changelog (`CHANGELOG.md`) **MUST** be reviewed and updated after every single task, feature addition, or architectural modification to guarantee 100% accurate synchronization with the codebase and release state.

---

## 1. Overview & Project Specification

**Re:ANIME Companion (iOS)** is an open-source (GPL-3.0) native **SwiftUI** + **WKWebView** companion application for **Re:ANIME**, built for iOS 17+ (iPhone & iPad) and designed to be compiled via **XcodeGen** and **GitHub Actions** into an unsigned `.ipa` for sideloading with **SideStore**, **AltStore**, **LiveContainer**, or **TrollStore**.

- **Repository**: `https://github.com/stefanutz0/reanime-ios`
- **Default Branch**: `main`
- **Bundle Identifier**: `com.reanime.companion.ios`
- **Deployment Target**: iOS 17.0+ (`TARGETED_DEVICE_FAMILY: "1,2"`, `arm64`)
- **Swift Version**: Swift 5.10 / Xcode 16.0
- **Theme**: OLED Dark (`#08090D`) + Re:ANIME Lime Accent (`#84CC16`)
- **License**: GNU General Public License v3.0 (GPL-3.0)

---

## 2. File Hierarchy

```
reanime-ios/
├── .github/
│   └── workflows/
│       └── build-ipa.yml               # macOS-15 XcodeGen + xcodebuild unsigned .ipa & GitHub Release pipeline
├── docs/
│   └── banner.png                      # Project README hero banner
├── Sources/
│   ├── App/
│   │   └── ReAnimeApp.swift            # @main SwiftUI App entrypoint, environment objects & scene lifecycle
│   ├── Core/
│   │   ├── AccountManager.swift        # Multi-account profile store backed by iOS 17+ WKWebsiteDataStore(forIdentifier:)
│   │   ├── AdBlocker.swift             # WKContentRuleList (v2) ad/tracker/popup blocker with mirror & CDN allowlist
│   │   ├── AppLockManager.swift        # LocalAuthentication (Face ID / Touch ID / Passcode) & privacy blur state
│   │   ├── AppSettings.swift           # @AppStorage settings & ReAnimeMirror enum (reanime.to, reanime.cz)
│   │   ├── AudioSessionManager.swift   # AVAudioSession (.playback / .moviePlayback) for PiP & background audio
│   │   ├── DiscordRpcManager.swift     # Native Swift Discord Gateway v10 WebSocket client for "Watching" RPC
│   │   └── UpdateChecker.swift         # GitHub Releases API checker & SideStore/AltStore/TrollStore deep-link installer
│   ├── Views/
│   │   ├── ContentView.swift           # Root view: update banner, progress bar, ReAnimeWebView & bottom toolbar
│   │   ├── LockScreenView.swift        # Biometric lock overlay shown when App Lock is active
│   │   └── SettingsView.swift          # Accounts, mirrors, adblock, gestures, Discord RPC, app lock & updater UI
│   └── Web/
│       ├── ReAnimePlayerScript.swift   # Injected JS bridge: ArtPlayer gestures, PiP enforcement, watchlist fix, RPC & account detection
│       └── ReAnimeWebView.swift        # UIViewRepresentable WKWebView wrapper, navigation delegate & JS-to-Swift bridge
├── .gitignore                          # Excludes build/, DerivedData, *.xcodeproj, *.ipa, xcuserdata
├── AGENTS.md                           # Technical architecture & mandatory agent maintenance guide
├── CHANGELOG.md                        # Semantic version history
├── LICENSE                             # GNU General Public License v3.0
├── project.yml                         # XcodeGen project specification (targets, Info.plist, build settings)
└── README.md                           # Public documentation, features, sideloading & updater guide
```

---

## 3. Core Architecture & Subsystems

### 3.1. WebView & JavaScript Bridge (`Sources/Web/`)
- **`ReAnimeWebView.swift`**: Wraps `WKWebView` with per-profile `WKWebsiteDataStore(forIdentifier:)`, pull-to-refresh, swipe back/forward navigation, popup/redirect interception via `AdBlocker.shouldBlockNavigation`, and a `WKScriptMessageHandler` (`reanimeBridge`).
- **`ReAnimePlayerScript.swift`**: Injected into both the main Re:ANIME frame and the `flixcloud.cc` ArtPlayer iframe:
  - Enforces `playsinline`, `webkit-playsinline`, and removes `disablepictureinpicture` on all `<video>` elements via `MutationObserver`.
  - Adds double-tap seek (±10s) and hold-for-2x playback speed gestures on ArtPlayer (togglable via `AppSettings.playerGesturesEnabled`).
  - Patches `history.replaceState` → `history.pushState` on `/watchlist?page=` so iOS back-swipe works cleanly.
  - Auto-detects logged-in username/avatar via `/api/v1/user/ws-ticket` and reports `accountDetected` to `AccountManager`.
  - Reports active anime title & episode state (`watchState`) to `DiscordRpcManager`.

### 3.2. Ad & Popup Blocker (`Sources/Core/AdBlocker.swift`)
- Compiles and caches `WKContentRuleList` (`com.reanime.companion.adblock.v2`) blocking major ad networks, trackers, and pop-under resources.
- Explicitly exempts `*reanime.to`, `*reanime.cz`, `*flixcloud.cc`, `*cloudflare.com`, `*challenges.cloudflare.com`, `*anilist.co`, Google Fonts, jsDelivr, and cdnjs.

### 3.3. Multi-Account Isolation (`Sources/Core/AccountManager.swift`)
- Uses iOS 17+ `WKWebsiteDataStore(forIdentifier: UUID)` so each account profile maintains completely isolated cookies, localStorage, and login sessions.

### 3.4. Discord Rich Presence (`Sources/Core/DiscordRpcManager.swift`)
- Connects directly to `wss://gateway.discord.gg/?v=10&encoding=json` using `URLSessionWebSocketTask`, handles Gateway Hello/Heartbeat/Identify, and updates the user's "Watching" presence when `ReAnimePlayerScript` reports watch state changes.

### 3.5. In-App Update Checker (`Sources/Core/UpdateChecker.swift`)
- Queries `https://api.github.com/repos/{githubRepo}/releases/latest`.
- Compares semantic versions against `CFBundleShortVersionString` (`MARKETING_VERSION`).
- Locates the `.ipa` release asset and triggers `sidestore://install?url=`, `altstore://install?url=`, or `apple-magnifier://install?url=` (TrollStore), falling back to Safari for LiveContainer or manual sideloading.

### 3.6. Audio, PiP & Privacy (`AudioSessionManager.swift`, `AppLockManager.swift`)
- `AudioSessionManager` configures `AVAudioSession` with `.playback` / `.moviePlayback` and `UIBackgroundModes: audio` so Picture-in-Picture and background playback continue uninterrupted.
- `AppLockManager` uses `LocalAuthentication` (Face ID / Touch ID / device passcode) and blurs the viewport when backgrounded.

---

## 4. Build & Release Pipeline (XcodeGen + GitHub Actions)

Because the project is developed cross-platform (including Windows), the `.xcodeproj` is **not** committed to Git. Instead, it is generated on demand from `project.yml`:

1. **Workflow**: `.github/workflows/build-ipa.yml` runs on `macos-15` on every push to `main`, every `v*` tag push, pull requests to `main`, or manual `workflow_dispatch`.
2. **Steps**:
   - Installs `xcodegen` via Homebrew and runs `xcodegen generate`.
   - Builds an unsigned Release `.app` with `xcodebuild -project ReAnimeIOS.xcodeproj -scheme ReAnimeIOS -configuration Release -sdk iphoneos CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO AD_HOC_CODE_SIGNING_ALLOWED=YES build`.
   - Packages `Payload/ReAnime.app` into `build/ReAnime-iOS-unsigned.ipa`.
   - Uploads `ReAnime-iOS-unsigned-ipa` as a 30-day GitHub Actions artifact.
   - On `v*` tag pushes, automatically creates a GitHub Release via `softprops/action-gh-release@v2` with `ReAnime-iOS-unsigned.ipa` attached and auto-generated release notes.

### Release Checklist
1. Bump `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml`.
2. Update `CHANGELOG.md` and `AGENTS.md`.
3. Commit to `main` and push a matching tag (e.g., `git tag v0.2.0 && git push origin main --tags`).
