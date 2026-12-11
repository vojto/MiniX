import AuthenticationServices
import SwiftUI
import Foundation
import Observation

/*
 * The signed-in X accounts and their logins.
 * Each account (profile + tokens) is one Keychain item, loaded at launch.
 * signIn adds or updates an account, signOut removes it, and client(for:)
 * hands out an XClient with a fresh token, renewing and saving it when needed.
 */

struct Account: Identifiable, Hashable, Codable {
    let id: String
    var name: String
    var handle: String
    var avatarURL: URL? = nil
}

@Observable final class AccountStore {
    private(set) var accounts: [Account] = []
    private var logins: [String: Login] = [:]
    /// One renewal at a time per account. X rotates refresh tokens, so two renewals
    /// racing with the same token would leave one of them holding a dead token.
    private var refreshes: [String: Task<XTokens, Error>] = [:]

    private struct Login: Codable {
        var account: Account
        var tokens: XTokens
        var addedAt: Date
    }

    init() {
        do {
            let decoder = JSONDecoder()
            for (id, data) in try Keychain.all() {
                if let login = try? decoder.decode(Login.self, from: data) { logins[id] = login }
            }
        } catch {
            Log.error("accounts", "Couldn't read the Keychain: \(error.localizedDescription)")
        }
        updateAccounts()
        Log.info("accounts", "Loaded \(accounts.count) account(s): \(accounts.map { "@\($0.handle)" }.joined(separator: ", "))")
    }

    /// Shows X's sign-in page, then saves the account. Signing in again to the same account updates it.
    @discardableResult
    func signIn(using session: WebAuthenticationSession) async throws -> Account {
        let tokens = try await XAuth.signIn(using: session)
        let user = try await XClient(accessToken: tokens.accessToken).me()
        let account = Account(id: user.id, name: user.name, handle: user.username, avatarURL: user.avatarURL)
        try save(Login(account: account, tokens: tokens, addedAt: logins[user.id]?.addedAt ?? .now))
        Log.info("accounts", "Signed in @\(account.handle) (\(account.id))")
        return account
    }

    func signOut(_ accountID: String) throws {
        try Keychain.delete(accountID)
        Log.info("accounts", "Signed out @\(logins[accountID]?.account.handle ?? accountID)")
        logins[accountID] = nil
        updateAccounts()
    }

    func client(for accountID: String) async throws -> XClient {
        guard var login = logins[accountID] else { throw XAuth.Failure(message: "This account isn't signed in.") }
        if login.tokens.isExpiringSoon {
            Log.info("accounts", "Token for @\(login.account.handle) expires soon, renewing\(refreshes[accountID] == nil ? "" : " (joining a renewal already running)")")
            let task = refreshes[accountID] ?? Task { try await XAuth.refresh(login.tokens) }
            refreshes[accountID] = task
            defer { refreshes[accountID] = nil }
            login.tokens = try await task.value
            try save(login)
        }
        return XClient(accessToken: login.tokens.accessToken)
    }

    private func save(_ login: Login) throws {
        try Keychain.save(try JSONEncoder().encode(login), for: login.account.id)
        logins[login.account.id] = login
        updateAccounts()
    }

    private func updateAccounts() {
        accounts = logins.values.sorted { $0.addedAt < $1.addedAt }.map(\.account)
    }
}
