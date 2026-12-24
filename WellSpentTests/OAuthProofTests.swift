import Foundation
import Testing
@testable import WellSpent

@Suite("OAuthProof")
struct OAuthProofTests {
    @Test("the S256 challenge matches the RFC 7636 appendix B example")
    func challengeMatchesRFCVector() {
        let challenge = OAuthProof.codeChallenge(forVerifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk")
        #expect(challenge == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    @Test("the nonce hash is lowercase SHA-256 hex")
    func nonceHash() {
        #expect(OAuthProof.sha256Hex("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    @Test("a random token is 43 URL-safe characters, valid as a PKCE verifier, and never repeats")
    func randomTokenShape() {
        let tokens = (0..<20).map { _ in OAuthProof.randomToken() }
        #expect(Set(tokens).count == 20)
        for token in tokens {
            #expect(token.count == 43)
            #expect(token.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
        }
    }
}
