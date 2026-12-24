import Foundation
import Security

/// Reads and writes the JWT access token to the Keychain. Every method is a
/// synchronous, thread-safe call into the Security framework (Keychain's C API
/// is inherently thread-safe), so this is safe to call from the networking
/// layer's `TokenProvider` closure on any thread — not just the main actor.
nonisolated final class KeychainTokenStore: Sendable {
    private let service: String

    init(service: String = "com.bewellspent.WellSpent.accessToken") {
        self.service = service
    }

    func readToken() -> String? {
        KeychainAccessibility.read(baseQuery())
    }

    func save(token: String) {
        KeychainAccessibility.write(token, for: baseQuery())
    }

    func deleteToken() {
        SecItemDelete(baseQuery() as CFDictionary)
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
        ]
    }
}
