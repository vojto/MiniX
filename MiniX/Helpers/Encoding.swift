import Foundation

/*
 * Encoding helpers.
 * base64URLEncoded is base64 that is safe inside URLs (no "+", "/" or "=" padding),
 * as OAuth PKCE requires for the code verifier and challenge.
 */

extension Data {
    var base64URLEncoded: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
