import Foundation
import LocalAuthentication

/// Manages Face ID / Touch ID / device passcode locking for the companion app.
@MainActor
final class AppLockManager: ObservableObject {
    @Published var isUnlocked = true
    @Published var lastError: String?

    func lockIfNeeded(enabled: Bool) {
        if enabled {
            isUnlocked = false
        }
    }

    func authenticate() {
        let context = LAContext()
        var error: NSError?

        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            let reason = "Unlock Re:ANIME Companion"
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, authError in
                Task { @MainActor in
                    if success {
                        self.isUnlocked = true
                        self.lastError = nil
                    } else {
                        self.lastError = authError?.localizedDescription ?? "Authentication failed."
                    }
                }
            }
        } else {
            // No passcode/biometrics configured on device; allow access.
            self.isUnlocked = true
            self.lastError = error?.localizedDescription
        }
    }
}
