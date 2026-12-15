import Foundation
import LocalAuthentication

/// Manages Face ID / Touch ID / device passcode locking for the companion app.
@MainActor
final class AppLockManager: ObservableObject {
    @Published var isUnlocked = true
    @Published var lastError: String?
    private var isAuthenticating = false

    func lockIfNeeded(enabled: Bool) {
        if enabled {
            isUnlocked = false
        }
    }

    func authenticate() {
        guard !isAuthenticating else { return }
        let context = LAContext()
        var error: NSError?

        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            isAuthenticating = true
            let reason = "Unlock Re:ANIME Companion"
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, authError in
                Task { @MainActor in
                    self.isAuthenticating = false
                    if success {
                        self.isUnlocked = true
                        self.lastError = nil
                    } else {
                        self.lastError = authError?.localizedDescription ?? "Authentication failed."
                    }
                }
            }
        } else {
            self.isUnlocked = true
            self.lastError = error?.localizedDescription
        }
    }
}
