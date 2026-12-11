import Foundation
import SwiftData

/*
 * Per-account bookkeeping that isn't a secret: where refresh left off and the new-post draft.
 * newestMentionID and newestOwnPostID let refresh ask X for "only newer than this",
 * so a refresh with nothing new costs almost nothing. Both nil means never synced.
 */

@Model final class AccountState {
    @Attribute(.unique) var accountID: String
    var newestMentionID: String?
    var newestOwnPostID: String?
    var newPostDraft = ""

    init(accountID: String) {
        self.accountID = accountID
    }

    var hasSynced: Bool { newestMentionID != nil || newestOwnPostID != nil }
}
