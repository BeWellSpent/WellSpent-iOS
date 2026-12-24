import Foundation

/// Holds a tapped invite-link token in the Keychain until it is accepted or dismissed.
nonisolated enum PendingInviteStore {
    private static let legacyDefaultsKey = "pendingInviteToken"
    private static let store = KeychainTokenStore(service: "com.bewellspent.WellSpent.pendingInviteToken")

    /// Moves a token an older build left in UserDefaults into the Keychain, then deletes the plaintext copy.
    static func read() -> String? {
        if let legacy = UserDefaults.standard.string(forKey: legacyDefaultsKey) {
            store.save(token: legacy)
            UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
        }
        return store.readToken()
    }

    static func write(_ token: String?) {
        if let token {
            store.save(token: token)
        } else {
            store.deleteToken()
        }
    }
}
