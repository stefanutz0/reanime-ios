import Foundation

/// Lightweight native Swift Discord Gateway WebSocket client for Rich Presence ("Watching").
@MainActor
final class DiscordRpcManager: ObservableObject {
    @Published var isConnected = false
    @Published var statusText = "Disconnected"

    private var webSocketTask: URLSessionWebSocketTask?
    private var heartbeatTask: Task<Void, Never>?
    private var receiveTask: Task<Void, Never>?
    private var lastSequence: Int?
    private var activeToken: String = ""

    private var currentTitle: String = ""
    private var currentEpisode: String = ""
    private var isWatching: Bool = false

    func connect(token: String) {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            disconnect()
            return
        }
        if isConnected && activeToken == trimmed { return }

        disconnect()
        activeToken = trimmed
        statusText = "Connecting..."

        guard let url = URL(string: "wss://gateway.discord.gg/?v=10&encoding=json") else { return }
        let task = URLSession.shared.webSocketTask(with: url)
        self.webSocketTask = task
        task.resume()
        listen()
    }

    func disconnect() {
        heartbeatTask?.cancel()
        receiveTask?.cancel()
        heartbeatTask = nil
        receiveTask = nil
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        isConnected = false
        statusText = "Disconnected"
    }

    func updateWatchState(watching: Bool, title: String, episode: String) {
        self.isWatching = watching
        self.currentTitle = title
        self.currentEpisode = episode
        guard isConnected else { return }
        sendPresence()
    }

    private func listen() {
        receiveTask = Task { [weak self] in
            while let self, let task = self.webSocketTask, !Task.isCancelled {
                do {
                    let message = try await task.receive()
                    if case .string(let text) = message {
                        self.handleGatewayMessage(text)
                    }
                } catch {
                    self.isConnected = false
                    self.statusText = "Disconnected"
                    break
                }
            }
        }
    }

    private func handleGatewayMessage(_ text: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let op = json["op"] as? Int else { return }

        if let s = json["s"] as? Int {
            lastSequence = s
        }

        switch op {
        case 10: // Hello
            if let d = json["d"] as? [String: Any],
               let intervalMs = d["heartbeat_interval"] as? Double {
                startHeartbeat(intervalSeconds: intervalMs / 1000.0)
                sendIdentify()
            }
        case 0: // Dispatch
            if let t = json["t"] as? String, t == "READY" {
                isConnected = true
                statusText = "Connected"
                sendPresence()
            }
        default:
            break
        }
    }

    private func startHeartbeat(intervalSeconds: Double) {
        heartbeatTask?.cancel()
        heartbeatTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(intervalSeconds * 1_000_000_000))
                guard !Task.isCancelled else { break }
                let payload: [String: Any] = ["op": 1, "d": self.lastSequence as Any]
                self.sendJSON(payload)
            }
        }
    }

    private func sendIdentify() {
        let payload: [String: Any] = [
            "op": 2,
            "d": [
                "token": activeToken,
                "properties": [
                    "os": "iOS",
                    "browser": "ReAnimeCompanion",
                    "device": "iPhone"
                ],
                "intents": 0
            ]
        ]
        sendJSON(payload)
    }

    private func sendPresence() {
        var activities: [[String: Any]] = []
        if isWatching && !currentTitle.isEmpty {
            let nowMs = Int(Date().timeIntervalSince1970 * 1000)
            activities.append([
                "name": "Re:ANIME",
                "type": 3, // Watching
                "details": currentTitle,
                "state": currentEpisode.isEmpty ? "Watching" : "Episode \(currentEpisode)",
                "timestamps": ["start": nowMs]
            ])
        }

        let payload: [String: Any] = [
            "op": 3,
            "d": [
                "since": NSNull(),
                "activities": activities,
                "status": "online",
                "afk": false
            ]
        ]
        sendJSON(payload)
    }

    private func sendJSON(_ dict: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: dict),
              let str = String(data: data, encoding: .utf8) else { return }
        webSocketTask?.send(.string(str)) { _ in }
    }
}
