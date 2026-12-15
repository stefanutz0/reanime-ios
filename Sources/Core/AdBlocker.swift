import WebKit

/// Compiles and caches a WKContentRuleList to block ad networks, pop-unders,
/// and trackers inside the Re:ANIME WebView while exempting Re:ANIME mirrors,
/// flixcloud.cc player streams, Cloudflare challenges, and essential CDNs.
final class AdBlocker {
    static let shared = AdBlocker()
    private let ruleListIdentifier = "com.reanime.companion.adblock.v2"
    private var cachedRuleList: WKContentRuleList?

    private let allowedDomains = [
        "*reanime.to", "*reanime.cz", "*flixcloud.cc",
        "*cloudflare.com", "*challenges.cloudflare.com",
        "*anilist.co", "*fonts.googleapis.com", "*fonts.gstatic.com",
        "*cdn.jsdelivr.net", "*cdnjs.cloudflare.com"
    ]

    private init() {}

    private var rulesJSON: String {
        let unless = allowedDomains.map { "\"\($0)\"" }.joined(separator: ", ")
        return """
        [
          {
            "trigger": {
              "url-filter": ".*(doubleclick\\\\.net|googlesyndication\\\\.com|googleadservices\\\\.com|adservice\\\\.google\\\\.|google-analytics\\\\.com|googletagmanager\\\\.com|popads\\\\.net|popcash\\\\.net|propellerads\\\\.com|exoclick\\\\.com|juicyads\\\\.com|trafficjunky\\\\.net|adsterra\\\\.com|hilltopads\\\\.net|clickadu\\\\.com|monetag\\\\.com|acscdn\\\\.com|dtscout\\\\.com|histats\\\\.com|yandex\\\\.ru/metrika|mc\\\\.yandex\\\\.ru|taboola\\\\.com|outbrain\\\\.com|mgid\\\\.com|revcontent\\\\.com|adnxs\\\\.com|rubiconproject\\\\.com|pubmatic\\\\.com|openx\\\\.net|criteo\\\\.com|scorecardresearch\\\\.com|quantserve\\\\.com|hotjar\\\\.com).*",
              "unless-domain": [\(unless)]
            },
            "action": {
              "type": "block"
            }
          },
          {
            "trigger": {
              "url-filter": ".*",
              "resource-type": ["popup"],
              "unless-domain": [\(unless)]
            },
            "action": {
              "type": "block"
            }
          }
        ]
        """
    }

    func loadRuleList(completion: @escaping (WKContentRuleList?) -> Void) {
        if let cached = cachedRuleList {
            completion(cached)
            return
        }

        WKContentRuleListStore.default().lookUpContentRuleList(forIdentifier: ruleListIdentifier) { [weak self] existing, _ in
            if let existing {
                self?.cachedRuleList = existing
                DispatchQueue.main.async { completion(existing) }
                return
            }

            guard let self else { return }
            WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: self.ruleListIdentifier,
                encodedContentRuleList: self.rulesJSON
            ) { ruleList, error in
                if let error {
                    print("[AdBlocker] Failed to compile content rules: \(error.localizedDescription)")
                }
                self.cachedRuleList = ruleList
                DispatchQueue.main.async {
                    completion(ruleList)
                }
            }
        }
    }

    /// Strict allowlist for main-frame navigations & popups:
    /// blocks 100% of third-party casino/pop-under redirects while allowing
    /// Re:ANIME mirrors, Cloudflare challenges, and OAuth login flows.
    func shouldBlockMainFrameNavigation(url: URL, allowedBaseHost: String) -> Bool {
        guard let host = url.host?.lowercased(), !host.isEmpty else { return false }

        let allowedMainHosts = [
            allowedBaseHost,
            "reanime.to",
            "reanime.cz",
            "challenges.cloudflare.com",
            "accounts.google.com",
            "discord.com",
            "anilist.co"
        ].filter { !$0.isEmpty }

        if allowedMainHosts.contains(where: { host == $0 || host.hasSuffix("." + $0) }) {
            return false
        }
        return true
    }

    func shouldBlockNavigation(url: URL, allowedBaseHost: String) -> Bool {
        guard let host = url.host?.lowercased() else { return false }

        // Always allow active Re:ANIME domain, flixcloud player, and Cloudflare challenges
        let safeHosts = [allowedBaseHost, "reanime.to", "reanime.cz", "flixcloud.cc", "challenges.cloudflare.com"]
        if safeHosts.contains(where: { host == $0 || host.hasSuffix("." + $0) }) {
            return false
        }

        let blockedKeywords = [
            "doubleclick", "popads", "popcash", "propellerads",
            "exoclick", "adsterra", "clickadu", "monetag", "hilltopads",
            "juicyads", "trafficjunky", "acscdn", "dtscout", "casino", "bet"
        ]
        return blockedKeywords.contains(where: { host.contains($0) })
    }
}
