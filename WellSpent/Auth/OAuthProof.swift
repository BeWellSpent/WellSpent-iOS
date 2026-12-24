import CryptoKit
import Foundation
import Security

/// The one-time secrets that bind a sign-in to this device: a nonce for Apple, a PKCE verifier for Google.
nonisolated enum OAuthProof {
    /// 32 random bytes as unpadded base64url (43 characters), valid as both a PKCE verifier and a nonce.
    static func randomToken() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        // A failed system RNG must not fall back to a guessable value.
        precondition(status == errSecSuccess, "SecRandomCopyBytes failed: \(status)")
        return base64URL(Data(bytes))
    }

    /// What goes into the Apple authorization request; the raw value goes to our server.
    static func sha256Hex(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// PKCE S256: base64url(SHA-256(verifier)).
    static func codeChallenge(forVerifier verifier: String) -> String {
        base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
