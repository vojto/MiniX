import Foundation
import SwiftData

/*
 * One X post saved on this Mac: someone's mention, your own post, or a reply in a thread.
 * Posts are shared by all accounts. They're grouped into threads by conversationID,
 * which is the ID of the post that started the thread. Sync writes them; the UI reads them.
 */

@Model final class StoredPost {
    @Attribute(.unique) var id: String
    var conversationID: String
    var authorID: String
    var text: String
    var createdAt: Date
    var replyToID: String?
    var likeCount = 0
    var repostCount = 0
    var replyCount = 0
    var quoteCount = 0
    var viewCount = 0
    /// Pictures and video previews, in order. Empty for text-only posts.
    var media: [PostMedia] = []

    init(id: String, conversationID: String, authorID: String, text: String, createdAt: Date, replyToID: String?) {
        self.id = id
        self.conversationID = conversationID
        self.authorID = authorID
        self.text = text
        self.createdAt = createdAt
        self.replyToID = replyToID
    }

    var isRoot: Bool { id == conversationID }
}
