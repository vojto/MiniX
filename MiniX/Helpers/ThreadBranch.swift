import Foundation

/*
 * Picks your part of a thread. A big thread (say, a company's announcement you replied to)
 * can have hundreds of replies from strangers; you only care about the ones around you.
 *
 * Kept: the first post, your posts, posts that mention you, every post above those in the
 * reply chain, and every reply below them. Example: in a thread with 300 replies where you
 * answered once and two people answered you, you see 4 posts: theirs, yours and the two.
 * In a thread you started, everything replies to you, so everything is kept.
 *
 * X also counts being tagged in a photo as a mention, with no "@you" in the text. When
 * nothing in a thread is yours or names you, the whole thread is kept.
 */

enum ThreadBranch {
    /// Posts must be sorted oldest first; the result keeps that order.
    static func posts(_ posts: [StoredPost], accountID: String, handle: String?) -> [StoredPost] {
        let byID = Dictionary(posts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var kept = Set<String>()

        // Yours, mentioning you, or replying to one of those (parents come before replies).
        for post in posts where post.authorID == accountID || mentions(post.text, handle) || post.replyToID.map(kept.contains) == true {
            kept.insert(post.id)
        }
        if kept.isEmpty { return posts }
        // Everything above them, so you can see what they answer.
        for id in kept {
            var parent = byID[id]?.replyToID
            while let id = parent, let post = byID[id], kept.insert(id).inserted {
                parent = post.replyToID
            }
        }
        return posts.filter { $0.isRoot || kept.contains($0.id) }
    }

    private static func mentions(_ text: String, _ handle: String?) -> Bool {
        guard let handle, !handle.isEmpty else { return false }
        return text.range(of: "@\(handle)\\b", options: [.regularExpression, .caseInsensitive]) != nil
    }
}
