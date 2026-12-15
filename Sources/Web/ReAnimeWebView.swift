import SwiftUI
import WebKit

/// Observable controller bridging SwiftUI toolbars with the underlying WKWebView.
@MainActor
final class WebViewController: ObservableObject {
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    @Published var currentTitle = "Re:ANIME"
    @Published var currentURL: URL?
    @Published var estimatedProgress: Double = 0

    weak var webView: WKWebView?

    func load(urlString: String) {
        guard let url = URL(string: urlString) else { return }
        webView?.load(URLRequest(url: url))
    }

    func goBack() { webView?.goBack() }
    func goForward() { webView?.goForward() }
    func reload() { webView?.reload() }

    /// Triggers Picture-in-Picture on the active HTML5 <video> element if present.
    func requestPictureInPicture() {
        let js = """
        (function() {
            const videos = Array.from(document.querySelectorAll('video'));
            const active = videos.find(v => !v.paused && v.readyState > 1) || videos[0];
            if (!active) return 'no-video';
            if (active.webkitSupportsPresentationMode && active.webkitSupportsPresentationMode('picture-in-picture')) {
                const next = active.webkitPresentationMode === 'picture-in-picture' ? 'inline' : 'picture-in-picture';
                active.webkitSetPresentationMode(next);
                return 'webkit-' + next;
            }
            if (document.pictureInPictureEnabled && active.requestPictureInPicture) {
                active.requestPictureInPicture().catch(() => {});
                return 'standard-pip';
            }
            return 'unsupported';
        })();
        """
        webView?.evaluateJavaScript(js, completionHandler: nil)
    }
}

struct ReAnimeWebView: UIViewRepresentable {
    let url: URL
    let accountID: UUID
    let adBlockEnabled: Bool
    let gesturesEnabled: Bool
    @ObservedObject var controller: WebViewController
    var onAccountDetected: ((String, String?) -> Void)?
    var onWatchStateChanged: ((Bool, String, String) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()

        // Isolated cookie & localStorage container per account (iOS 17+)
        config.websiteDataStore = WKWebsiteDataStore(forIdentifier: accountID)

        // Enable inline playback & native iOS Picture-in-Picture
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        // Register native JS bridge
        config.userContentController.add(context.coordinator, name: "reanimeBridge")

        // Inject Re:ANIME player enhancements (also runs in flixcloud.cc iframe)
        let helperScript = WKUserScript(
            source: ReAnimePlayerScript.build(gesturesEnabled: gesturesEnabled),
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: false
        )
        config.userContentController.addUserScript(helperScript)

        if adBlockEnabled {
            AdBlocker.shared.loadRuleList { ruleList in
                if let ruleList {
                    config.userContentController.add(ruleList)
                }
            }
        }

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        // Re:ANIME OLED black surface (#08090D)
        webView.backgroundColor = UIColor(red: 8/255, green: 9/255, blue: 13/255, alpha: 1.0)
        webView.scrollView.backgroundColor = webView.backgroundColor

        // Pull-to-refresh
        let refreshControl = UIRefreshControl()
        refreshControl.tintColor = UIColor(red: 132/255, green: 204/255, blue: 22/255, alpha: 1.0)
        refreshControl.addTarget(
            context.coordinator,
            action: #selector(Coordinator.handleRefresh(_:)),
            for: .valueChanged
        )
        webView.scrollView.refreshControl = refreshControl

        context.coordinator.observe(webView: webView)

        controller.webView = webView
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.invalidateObservations()
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "reanimeBridge")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var parent: ReAnimeWebView
        private var progressObservation: NSKeyValueObservation?
        private var titleObservation: NSKeyValueObservation?
        private var lastCrashReloadAt: Date = .distantPast

        init(_ parent: ReAnimeWebView) {
            self.parent = parent
        }

        func invalidateObservations() {
            progressObservation?.invalidate()
            titleObservation?.invalidate()
            progressObservation = nil
            titleObservation = nil
        }

        func observe(webView: WKWebView) {
            progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] wv, _ in
                Task { @MainActor in
                    self?.parent.controller.estimatedProgress = wv.estimatedProgress
                }
            }
            titleObservation = webView.observe(\.title, options: [.new]) { [weak self] wv, _ in
                Task { @MainActor in
                    if let title = wv.title, !title.isEmpty {
                        self?.parent.controller.currentTitle = title
                    }
                }
            }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            // Security: only accept bridge messages from the main frame on trusted Re:ANIME hosts
            guard message.name == "reanimeBridge",
                  message.frameInfo.isMainFrame else { return }

            let originHost = message.frameInfo.securityOrigin.host.lowercased()
            let allowedHost = parent.url.host?.lowercased() ?? ""
            let trustedHosts = [allowedHost, "reanime.to", "reanime.cz"].filter { !$0.isEmpty }
            guard trustedHosts.contains(where: { originHost == $0 || originHost.hasSuffix("." + $0) }) else {
                return
            }

            guard let body = message.body as? [String: Any],
                  let type = body["type"] as? String,
                  let payload = body["payload"] as? [String: Any] else { return }

            Task { @MainActor in
                switch type {
                case "accountDetected":
                    if let username = payload["username"] as? String, !username.isEmpty {
                        let avatar = payload["avatarURL"] as? String
                        parent.onAccountDetected?(username, avatar)
                    }
                case "watchState":
                    let watching = payload["watching"] as? Bool ?? false
                    let title = payload["title"] as? String ?? ""
                    let episode = payload["episode"] as? String ?? ""
                    parent.onWatchStateChanged?(watching, title, episode)
                default:
                    break
                }
            }
        }

        @objc func handleRefresh(_ sender: UIRefreshControl) {
            parent.controller.reload()
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            Task { @MainActor in
                parent.controller.isLoading = true
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.scrollView.refreshControl?.endRefreshing()
            Task { @MainActor in
                parent.controller.isLoading = false
                parent.controller.canGoBack = webView.canGoBack
                parent.controller.canGoForward = webView.canGoForward
                parent.controller.currentURL = webView.url
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            webView.scrollView.refreshControl?.endRefreshing()
            Task { @MainActor in
                parent.controller.isLoading = false
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            webView.scrollView.refreshControl?.endRefreshing()
            Task { @MainActor in
                parent.controller.isLoading = false
            }
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            // Auto-recover from iOS memory-pressure WebContent termination (throttled to avoid loops)
            let now = Date()
            if now.timeIntervalSince(lastCrashReloadAt) > 3.0 {
                lastCrashReloadAt = now
                webView.reload()
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let targetURL = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            if parent.adBlockEnabled, let baseHost = parent.url.host?.lowercased() {
                let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
                if isMainFrame {
                    if AdBlocker.shared.shouldBlockMainFrameNavigation(url: targetURL, allowedBaseHost: baseHost) {
                        decisionHandler(.cancel)
                        return
                    }
                } else if AdBlocker.shared.shouldBlockNavigation(url: targetURL, allowedBaseHost: baseHost) {
                    decisionHandler(.cancel)
                    return
                }
            }

            decisionHandler(.allow)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            // Strictly drop ALL third-party popups (e.g. casino click-hijacks from video player)
            if let url = navigationAction.request.url {
                let baseHost = parent.url.host?.lowercased() ?? ""
                if !parent.adBlockEnabled || !AdBlocker.shared.shouldBlockMainFrameNavigation(url: url, allowedBaseHost: baseHost) {
                    webView.load(navigationAction.request)
                }
            }
            return nil
        }
    }
}
