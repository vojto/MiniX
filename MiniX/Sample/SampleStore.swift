import Foundation
import Observation

/*
 * Fake data for building the UI before the real X API and database exist.
 * MainView reads accounts, conversations and drafts from here. Step 3 of the
 * build plan replaces this with the SwiftData cache filled by the sync layer.
 */

struct Account: Identifiable, Hashable {
    let id: String
    let name: String
    let handle: String
}

struct Person: Hashable {
    let name: String
    let handle: String
}

struct Post: Identifiable, Hashable {
    let id: String
    let author: Person
    let date: Date
    let text: String
    let isMine: Bool
}

struct Conversation: Identifiable, Hashable {
    let id: String
    let accountID: String
    let person: Person
    var posts: [Post]
    var isUnread: Bool

    var lastPost: Post { posts[posts.count - 1] }
}

/// What the middle column has selected: the pinned "New Post" row or a conversation.
enum ConversationSelection: Hashable {
    case newPost
    case conversation(String)
}

@Observable final class SampleStore {
    var accounts: [Account] = [
        Account(id: "vojto", name: "Vojto", handle: "vojto"),
        Account(id: "minix", name: "MiniX", handle: "minixapp"),
        Account(id: "studio", name: "Studio", handle: "studio")
    ]

    var conversations: [Conversation] = SampleStore.makeConversations()

    /// Drafts keyed by account ID + selection, so each thread and each account's new post keeps its own text.
    var drafts: [DraftKey: String] = [:]

    struct DraftKey: Hashable {
        let accountID: String
        let selection: ConversationSelection
    }

    func conversations(for accountID: String) -> [Conversation] {
        conversations
            .filter { $0.accountID == accountID }
            .sorted { $0.lastPost.date > $1.lastPost.date }
    }

    func unreadCount(for accountID: String) -> Int {
        conversations.filter { $0.accountID == accountID && $0.isUnread }.count
    }

    func markRead(_ conversationID: String) {
        guard let index = conversations.firstIndex(where: { $0.id == conversationID }) else { return }
        conversations[index].isUnread = false
    }

    func reply(to conversationID: String, text: String, as account: Account) {
        guard let index = conversations.firstIndex(where: { $0.id == conversationID }) else { return }
        let post = Post(id: UUID().uuidString, author: Person(name: account.name, handle: account.handle), date: .now, text: text, isMine: true)
        conversations[index].posts.append(post)
    }

    private static func makeConversations() -> [Conversation] {
        let alice = Person(name: "Alice Chen", handle: "alicechen")
        let marek = Person(name: "Marek Novák", handle: "mareknovak")
        let dev = Person(name: "Dev Patel", handle: "devpatel")
        let sara = Person(name: "Sara Lind", handle: "saralind")
        let jonas = Person(name: "Jonas Weber", handle: "jweber")
        let priya = Person(name: "Priya Rao", handle: "priyarao")
        let vojto = Person(name: "Vojto", handle: "vojto")

        func ago(_ minutes: Double) -> Date { .now.addingTimeInterval(-minutes * 60) }

        return [
            Conversation(id: "c1", accountID: "vojto", person: alice, posts: [
                Post(id: "c1-1", author: alice, date: ago(120), text: "@vojto the new build fixed the sync bug for me. Thanks for the quick turnaround!", isMine: false),
                Post(id: "c1-2", author: vojto, date: ago(60), text: "@alicechen Glad to hear it! Anything else acting up?", isMine: true),
                Post(id: "c1-3", author: alice, date: ago(12), text: "@vojto Nope, all smooth now. One small request: a dark menu bar icon?", isMine: false)
            ], isUnread: true),
            Conversation(id: "c2", accountID: "vojto", person: marek, posts: [
                Post(id: "c2-1", author: marek, date: ago(65), text: "@vojto are you still planning to open source the menu bar app?", isMine: false)
            ], isUnread: true),
            Conversation(id: "c3", accountID: "vojto", person: dev, posts: [
                Post(id: "c3-1", author: dev, date: ago(300), text: "Shoutout to @vojto for the tip on SwiftData migrations. Saved me a whole afternoon.", isMine: false),
                Post(id: "c3-2", author: vojto, date: ago(180), text: "@devpatel Happy it helped!", isMine: true)
            ], isUnread: false),
            Conversation(id: "c4", accountID: "vojto", person: sara, posts: [
                Post(id: "c4-1", author: sara, date: ago(1500), text: "@vojto what mic setup do you use for your videos?", isMine: false)
            ], isUnread: false),
            Conversation(id: "m1", accountID: "minix", person: jonas, posts: [
                Post(id: "m1-1", author: jonas, date: ago(25), text: "@minixapp is there a way to post from two accounts at once?", isMine: false)
            ], isUnread: true),
            Conversation(id: "m2", accountID: "minix", person: priya, posts: [
                Post(id: "m2-1", author: priya, date: ago(240), text: "Trying @minixapp today. Love how small it is.", isMine: false)
            ], isUnread: false)
        ]
    }
}
