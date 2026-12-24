import Security
import Foundation
import Testing
@testable import WellSpent

/// Exercises the real Simulator Keychain (works fine under `xcodebuild test`).
/// Each test uses a unique service name so tests can't interfere with each
/// other or with anything the running app itself might have stored.
@Suite("KeychainTokenStore")
struct KeychainTokenStoreTests {
    private func makeStore() -> KeychainTokenStore {
        KeychainTokenStore(service: "com.bewellspent.WellSpent.tests.\(UUID().uuidString)")
    }

    @Test("reading before anything is saved returns nil, not an error")
    func readBeforeSaveReturnsNil() {
        let store = makeStore()
        #expect(store.readToken() == nil)
    }

    @Test("save then read round-trips the same token")
    func saveThenReadRoundTrips() {
        let store = makeStore()
        store.save(token: "token-one")
        #expect(store.readToken() == "token-one")
    }

    @Test("saving again overwrites the previous token rather than failing")
    func savingTwiceOverwrites() {
        let store = makeStore()
        store.save(token: "first")
        store.save(token: "second")
        #expect(store.readToken() == "second")
    }

    @Test("delete removes the token")
    func deleteRemovesToken() {
        let store = makeStore()
        store.save(token: "to-delete")
        store.deleteToken()
        #expect(store.readToken() == nil)
    }

    @Test("deleting when nothing is stored does not throw or crash")
    func deleteWhenAbsentIsSafe() {
        let store = makeStore()
        store.deleteToken()
        #expect(store.readToken() == nil)
    }
}

/// Tokens must not leave the device through a backup or a restore (#161).
@Suite("KeychainAccessibility")
struct KeychainAccessibilityTests {
    private func attributes(service: String) -> [String: Any]? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? [String: Any]
    }

    private let deviceOnly = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String

    @Test("a saved token uses the device-only class")
    func newItemsAreDeviceOnly() {
        let service = "com.bewellspent.WellSpent.tests.\(UUID().uuidString)"
        let store = KeychainTokenStore(service: service)
        store.save(token: "t")
        #expect(attributes(service: service)?[kSecAttrAccessible as String] as? String == deviceOnly)
        store.deleteToken()
    }

    @Test("reading an item saved by an older build re-saves it as device-only")
    func readUpgradesOlderItems() {
        let service = "com.bewellspent.WellSpent.tests.\(UUID().uuidString)"
        SecItemAdd([
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecValueData as String: Data("old".utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ] as CFDictionary, nil)
        let store = KeychainTokenStore(service: service)

        #expect(store.readToken() == "old")
        #expect(attributes(service: service)?[kSecAttrAccessible as String] as? String == deviceOnly)
        store.deleteToken()
    }
}

@Suite("PendingInviteStore", .serialized)
struct PendingInviteStoreTests {
    @Test("a token an older build left in UserDefaults moves to the Keychain and the plaintext copy is removed")
    func migratesFromUserDefaults() {
        PendingInviteStore.write(nil)
        UserDefaults.standard.set("legacy-token", forKey: "pendingInviteToken")

        #expect(PendingInviteStore.read() == "legacy-token")
        #expect(UserDefaults.standard.string(forKey: "pendingInviteToken") == nil)
        #expect(PendingInviteStore.read() == "legacy-token")

        PendingInviteStore.write(nil)
        #expect(PendingInviteStore.read() == nil)
    }
}
