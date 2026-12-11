import AuthenticationServices
import SwiftUI
import CryptoKit
import Foundation

/*
 * Signs in to X and keeps logins fresh (OAuth 2.0 with PKCE).
 * signIn opens X's login page in a private browser sheet, waits for the
 * minix://callback redirect, then trades the one-time code for tokens.
 * refresh trades a refresh token for new tokens. X rotates refresh tokens:
 * the old one stops working, so the caller must save the new pair every time.
 */

struct XTokens: Codable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date

    /// Treat the token as expired 60 seconds early, so it can't run out mid-request.
    var isExpiringSoon: Bool { expiresAt.timeIntervalSinceNow < 60 }
}

enum XAuth {
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    static func signIn(using session: WebAuthenticationSession) async throws -> XTokens {
        let verifier = randomURLSafeString()
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncoded
        let state = randomURLSafeString()

        var components = URLComponents(url: XConfig.authorizeURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: XConfig.clientID),
            URLQueryItem(name: "redirect_uri", value: XConfig.redirectURI),
            URLQueryItem(name: "scope", value: XConfig.scopes.joined(separator: " ")),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256")
        ]

        // Ephemeral: no shared cookies, so each sign-in can be a different X account.
        let callback = try await session.authenticate(
            using: components.url!,
            callback: .customScheme(XConfig.callbackScheme),
            preferredBrowserSession: .ephemeral,
            additionalHeaderFields: [:]
        )

        let query = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { query.first { $0.name == name }?.value }

        if let error = value("error") {
            throw Failure(message: "X sign-in failed: \(value("error_description") ?? error)")
        }
        guard value("state") == state else { throw Failure(message: "X sign-in failed: the reply didn't match our request.") }
        guard let code = value("code") else { throw Failure(message: "X sign-in failed: no code came back.") }

        return try await requestTokens([
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": XConfig.redirectURI,
            "code_verifier": verifier
        ])
    }

    static func refresh(_ tokens: XTokens) async throws -> XTokens {
        try await requestTokens([
            "grant_type": "refresh_token",
            "refresh_token": tokens.refreshToken
        ])
    }

    private static func requestTokens(_ fields: [String: String]) async throws -> XTokens {
        var form = URLComponents()
        form.queryItems = (fields.merging(["client_id": XConfig.clientID]) { a, _ in a })
            .map { URLQueryItem(name: $0.key, value: $0.value) }

        var request = URLRequest(url: XConfig.tokenURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        // URLComponents leaves "+" alone, but a form body reads "+" as a space.
        request.httpBody = form.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B").data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0

        struct TokenResponse: Decodable {
            let access_token: String
            let refresh_token: String?
            let expires_in: Double
        }
        struct ErrorResponse: Decodable {
            let error: String
            let error_description: String?
        }

        guard status == 200, let body = try? JSONDecoder().decode(TokenResponse.self, from: data) else {
            let error = try? JSONDecoder().decode(ErrorResponse.self, from: data)
            Log.error("auth", "Token request (\(fields["grant_type"] ?? "?")) → \(status): \(error?.error ?? "unreadable answer")")
            throw Failure(message: "X login error (\(status)): \(error?.error_description ?? error?.error ?? String(decoding: data, as: UTF8.self))")
        }
        guard let refreshToken = body.refresh_token else {
            throw Failure(message: "X didn't send a refresh token, so the login would expire in 2 hours.")
        }
        Log.info("auth", "Got new tokens (\(fields["grant_type"] ?? "?")), valid for \(Int(body.expires_in / 60)) min")
        return XTokens(accessToken: body.access_token, refreshToken: refreshToken, expiresAt: .now.addingTimeInterval(body.expires_in))
    }

    private static func randomURLSafeString() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64URLEncoded
    }
}
