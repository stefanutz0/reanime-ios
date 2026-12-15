![Re:ANIME iOS Banner](docs/banner.png)

# Re:ANIME Companion (iOS)

[![iOS 17+](https://img.shields.io/badge/iOS-17.0%2B-000000?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-5.10-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-84CC16?style=for-the-badge)](LICENSE)
[![Build iOS IPA](https://github.com/stefanutz0/reanime-ios/actions/workflows/build-ipa.yml/badge.svg)](https://github.com/stefanutz0/reanime-ios/actions/workflows/build-ipa.yml)

An open-source (**GPL-3.0**) native **SwiftUI** & **WKWebView** iOS companion app for **Re:ANIME**, built for iPhone and iPad (iOS 17+) and compiled automatically via **GitHub Actions** into an unsigned `.ipa` ready for **SideStore**, **AltStore**, **LiveContainer**, or **TrollStore**.

---

## Features

- **OLED Dark Experience**: Native deep-black UI (`#08090D`) with Re:ANIME lime accents (`#84CC16`), pull-to-refresh, swipe back/forward navigation, and linear loading progress bar.
- **Mirror Switcher**: One-tap switching between `reanime.to` (default) and `reanime.cz` (mirror), plus custom domain support.
- **Player Gestures & ArtPlayer Enhancements**:
  - **Double-tap** left/right to seek ±10 seconds.
  - **Press-and-hold** for temporary 2x playback speed.
  - Enforced inline playback & Picture-in-Picture (`playsinline`, `webkit-playsinline`) on `flixcloud.cc` streams.
  - Fixed `/watchlist` pagination back-swipe navigation (`replaceState` → `pushState`).
- **AdBlocker v2 (`WKContentRuleList`)**: Blocks ad networks, trackers, and pop-unders while whitelisting Re:ANIME mirrors, `flixcloud.cc`, Cloudflare challenges, AniList, and essential CDNs.
- **Native Picture-in-Picture (PiP) & Background Audio**: Configured `AVAudioSession` (`.playback` / `.moviePlayback`) with one-tap PiP toolbar control.
- **Multi-Account Switcher**: Uses iOS 17+ `WKWebsiteDataStore(forIdentifier:)` for completely isolated cookies and sessions per profile, with automatic username detection.
- **Discord Rich Presence**: Optional native Swift Discord Gateway v10 WebSocket client that displays your live *"Watching"* anime title and episode.
- **Biometric / Passcode App Lock**: Face ID / Touch ID lock with automatic privacy blur when backgrounded.
- **In-App Update Checker**: Checks GitHub Releases automatically and triggers one-tap `.ipa` installation in SideStore, AltStore, or TrollStore.

---

## Sideloading Installation

Download the latest `ReAnime-iOS-unsigned.ipa` from the **[Releases](https://github.com/stefanutz0/reanime-ios/releases)** page (or from the **Actions** tab artifacts), then install using your preferred method:

### SideStore / AltStore
1. Download `ReAnime-iOS-unsigned.ipa` on your iPhone/iPad.
2. Open **SideStore** or **AltStore** → **My Apps** → tap **`+`** in the top-left corner.
3. Select `ReAnime-iOS-unsigned.ipa` and wait for signing & installation to finish.

### LiveContainer
1. Download `ReAnime-iOS-unsigned.ipa` to the iOS **Files** app.
2. Open **LiveContainer** → tap **`+`** → select `ReAnime-iOS-unsigned.ipa`.
3. Launch **Re:ANIME** directly from LiveContainer without using one of your 3 free Apple ID app slots.

### TrollStore
1. Download `ReAnime-iOS-unsigned.ipa` on your TrollStore-compatible device.
2. Share the `.ipa` to **TrollStore** (or tap it inside TrollStore) to install permanently with no 7-day resigning required.

---

## In-App Updater Guide

Re:ANIME Companion checks `https://api.github.com/repos/stefanutz0/reanime-ios/releases/latest` automatically on launch (and on demand in **Settings → Updates**):

1. When a newer release is published, a lime-green **"Update vX.Y.Z Available — Tap to Install"** banner appears at the top of the app.
2. Tap the banner (or **Install Update** in Settings):
   - If **SideStore**, **AltStore**, or **TrollStore** is installed, Re:ANIME deep-links directly into it (`sidestore://`, `altstore://`, or `apple-magnifier://`) with the `.ipa` URL.
   - Otherwise, it opens the `.ipa` download in Safari for **LiveContainer** or manual sideloading.

---

## Building from Source (GitHub Actions)

No Mac is required to build the `.ipa`:

1. Fork or clone this repository to GitHub.
2. Go to the **Actions** tab and run **Build iOS IPA** (runs automatically on every push to `main` or `v*` tag).
3. Download the `ReAnime-iOS-unsigned-ipa` artifact and unzip `ReAnime-iOS-unsigned.ipa`.

To generate the Xcode project locally on macOS:
```bash
brew install xcodegen
xcodegen generate
open ReAnimeIOS.xcodeproj
```

---

## Roadmap

- [x] **v0.1.0** — Phase 1 MVP (OLED WebView, PiP & Background Audio, Multi-Account Isolation, Face ID App Lock, CI/CD `.ipa` pipeline)
- [x] **v0.2.0** — Mirror Switcher, ArtPlayer Gestures (±10s / 2x hold), AdBlocker v2, Discord Rich Presence, In-App Update Checker
- [ ] **v0.3.0+** — Native video player integration (**KSPlayer** / `libmpv` / `libass`) for styled ASS/SRT subtitles in PiP
- [ ] Offline episode downloads with multi-audio & MKV export
- [ ] Swipe gestures for brightness & volume
- [ ] Android companion port

---

## License

Released under the **GNU General Public License v3.0 (GPL-3.0)**. See [LICENSE](LICENSE) for details.
