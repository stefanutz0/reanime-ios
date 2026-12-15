import WebKit

/// Compiles and caches a WKContentRuleList to block ad networks, pop-unders,
/// and trackers inside the Re:ANIME WebView while exempting Re:ANIME mirrors,
/// flixcloud.cc player streams, Cloudflare challenges, and essential CDNs.
final class AdBlocker {
    static let shared = AdBlocker()
    private let ruleListIdentifier = "com.reanime.companion.adblock.v2"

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
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: ruleListIdentifier,
            encodedContentRuleList: rulesJSON
        ) { ruleList, error in
            if let error {
                print("[AdBlocker] Failed to compile content rules: \(error.localizedDescription)")
            }
            DispatchQueue.main.async {
                completion(ruleList)
            }
        }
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
            "juicyads", "trafficjunky", "acscdn", "dtscout"
        ]
        return blockedKeywords.contains(where: { host.contains($0) })
    }
}
