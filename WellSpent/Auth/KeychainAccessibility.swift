import Foundation
import Security

/// Shared Keychain read/write for the small string items the auth layer keeps. Items stay readable after the first
/// unlock (pushes can wake the app) but never leave this device through a backup or a restore.
nonisolated enum KeychainAccessibility {
    private static let value = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

    /// Reads an item and quietly re-saves one written with the older, backup-able class.
    static func read(_ baseQuery: [String: Any]) -> String? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecReturnAttributes as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let item = result as? [String: Any],
              let data = item[kSecValueData as String] as? Data else { return nil }
        if (item[kSecAttrAccessible as String] as? String) != (value as String) {
            SecItemUpdate(baseQuery as CFDictionary, [kSecAttrAccessible as String: value] as CFDictionary)
        }
        return String(data: data, encoding: .utf8)
    }

    static func write(_ string: String, for baseQuery: [String: Any]) {
        let data = Data(string.utf8)
        let changes: [String: Any] = [kSecValueData as String: data, kSecAttrAccessible as String: value]
        if SecItemCopyMatching(baseQuery as CFDictionary, nil) == errSecSuccess {
            SecItemUpdate(baseQuery as CFDictionary, changes as CFDictionary)
        } else {
            SecItemAdd(baseQuery.merging(changes) { _, new in new } as CFDictionary, nil)
        }
    }
}
