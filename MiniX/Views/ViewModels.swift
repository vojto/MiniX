import Foundation

/*
 * Plain values the views draw: a person, a post, a conversation.
 * Views never touch the database directly. The screen containers (ThreadListScreen,
 * ThreadScreen) build these from the stored posts, users and threads, and previews
 * build them from SampleData. That keeps every view previewable with plain values.
 */

struct Person: Hashable {
    let name: String
    let handle: String
    var avatarURL: URL? = nil
}

struct PostStats: Hashable {
    var likes = 0
    var reposts = 0
    var replies = 0
    var views = 0
}

struct Post: Identifiable, Hashable {
    let id: String
    let author: Person
    let date: Date
    let text: String
    let isMine: Bool
    var stats = PostStats()
    var media: [PostMedia] = []

    /// The post on x.com.
    var link: URL { URL(string: "https://x.com/\(author.handle)/status/\(id)")! }
}

struct Conversation: Identifiable, Hashable {
    /// The X conversation ID: the ID of the post that started the thread.
    let id: String
    /// Who the thread is "with": whoever started it, or the first person we know of in it.
    let person: Person
    var posts: [Post]
    var isUnread: Bool

    var lastPost: Post? { posts.last }
    /// Who a reply goes to: the latest post by someone else, or the last post if they're all yours.
    var replyTarget: Post? { posts.last { !$0.isMine } ?? posts.last }
    /// The first post, when it's yours: its numbers show in the list.
    var myRootPost: Post? { posts.first.flatMap { $0.id == id && $0.isMine ? $0 : nil } }
}

/// What the middle column has selected: the pinned "New Post" row or a conversation.
enum ConversationSelection: Hashable {
    case newPost
    case conversation(String)
}

extension Conversation {
    /// Builds a conversation from what's saved, with only your part of it (ThreadBranch).
    /// Posts must be sorted oldest first.
    init(thread: StoredThread, posts allPosts: [StoredPost], users: [String: StoredUser]) {
        let posts = ThreadBranch.posts(allPosts, accountID: thread.accountID, handle: users[thread.accountID]?.handle)
        func person(_ id: String) -> Person {
            guard let user = users[id] else { return Person(name: "Unknown", handle: "unknown") }
            return Person(name: user.name, handle: user.handle, avatarURL: user.avatarURL)
        }
        let starterID = posts.first { $0.isRoot }?.authorID ?? posts.first?.authorID ?? thread.accountID
        self.init(
            id: thread.conversationID,
            person: person(starterID),
            posts: posts.map { post in
                Post(
                    id: post.id,
                    author: person(post.authorID),
                    date: post.createdAt,
                    text: post.media.isEmpty ? post.text : Self.withoutMediaLink(post.text),
                    isMine: post.authorID == thread.accountID,
                    stats: PostStats(likes: post.likeCount, reposts: post.repostCount, replies: post.replyCount, views: post.viewCount),
                    media: post.media
                )
            },
            isUnread: thread.isUnread
        )
    }

    /// X adds a link to the pictures at the end of the text ("Look at this https://t.co/abc").
    /// The pictures show under the text, so that last link is dropped.
    private static func withoutMediaLink(_ text: String) -> String {
        guard let range = text.range(of: #"\s*https://t\.co/\w+$"#, options: .regularExpression) else { return text }
        return String(text[..<range.lowerBound])
    }
}
