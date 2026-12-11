import Foundation
import SwiftData

/*
 * One row in an account's conversation list: a thread the account is part of.
 * A thread exists because someone mentioned the account in it, or the account started it.
 * Holds the per-account bits the posts don't: unread flag, reply draft, and when it was
 * last updated from X (opening a thread updates it at most every 5 minutes).
 */

@Model final class StoredThread {
    /// "accountID|conversationID": the same conversation can show up under two of your accounts.
    @Attribute(.unique) var key: String
    var accountID: String
    var conversationID: String
    var lastActivityAt: Date
    var isUnread = false
    var draft = ""
    var lastFetchedAt: Date?

    init(accountID: String, conversationID: String, lastActivityAt: Date) {
        self.key = Self.key(accountID: accountID, conversationID: conversationID)
        self.accountID = accountID
        self.conversationID = conversationID
        self.lastActivityAt = lastActivityAt
    }

    static func key(accountID: String, conversationID: String) -> String {
        "\(accountID)|\(conversationID)"
    }
}
