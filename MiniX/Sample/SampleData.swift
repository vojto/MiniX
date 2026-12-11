import Foundation

/*
 * Made-up conversations for SwiftUI previews only. The app itself shows what Sync saved.
 */

enum SampleData {
    static let me = Person(name: "Vojto", handle: "vojto")

    static let conversations: [Conversation] = {
        let alice = Person(name: "Alice Chen", handle: "alicechen")
        let marek = Person(name: "Marek Novák", handle: "mareknovak")
        func ago(_ minutes: Double) -> Date { .now.addingTimeInterval(-minutes * 60) }

        return [
            Conversation(id: "c1", person: alice, posts: [
                Post(id: "c1", author: alice, date: ago(120), text: "@vojto the new build fixed the sync bug for me. Thanks for the quick turnaround!", isMine: false, stats: PostStats(likes: 12, replies: 2, views: 840)),
                Post(id: "c1-2", author: me, date: ago(60), text: "@alicechen Glad to hear it! Anything else acting up?", isMine: true),
                Post(id: "c1-3", author: alice, date: ago(12), text: "@vojto Nope, all smooth now. One small request: a dark menu bar icon?", isMine: false)
            ], isUnread: true),
            Conversation(id: "c2", person: me, posts: [
                Post(id: "c2", author: me, date: ago(300), text: "Shipping the new build today. Sync is twice as fast.", isMine: true, stats: PostStats(likes: 4, reposts: 1, replies: 1, views: 312)),
                Post(id: "c2-2", author: marek, date: ago(65), text: "@vojto nice! Is it on TestFlight yet?", isMine: false)
            ], isUnread: false)
        ]
    }()
}
