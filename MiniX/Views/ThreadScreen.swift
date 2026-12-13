import SwiftData
import SwiftUI

/*
 * Right column for an open thread, wired to the database: reads the thread's posts and
 * hands them to ThreadView. When the thread opens, asks Sync to fetch new replies and
 * fresh numbers (Sync skips it if this thread was updated in the last 5 minutes).
 */

struct ThreadScreen: View {
    let account: Account
    let conversationID: String
    let sync: Sync
    let onDelete: (String) -> Void
    let onError: (Error) -> Void

    @Query private var threads: [StoredThread]
    @Query private var posts: [StoredPost]
    @Query private var users: [StoredUser]
    @State private var isUpdating = false

    init(account: Account, conversationID: String, sync: Sync, onDelete: @escaping (String) -> Void, onError: @escaping (Error) -> Void) {
        self.onDelete = onDelete
        self.account = account
        self.conversationID = conversationID
        self.sync = sync
        self.onError = onError
        let key = StoredThread.key(accountID: account.id, conversationID: conversationID)
        _threads = Query(filter: #Predicate<StoredThread> { $0.key == key })
        _posts = Query(filter: #Predicate<StoredPost> { $0.conversationID == conversationID }, sort: \.createdAt)
    }

    var body: some View {
        if let thread = threads.first {
            let usersByID = Dictionary(users.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            ThreadView(
                conversation: Conversation(thread: thread, posts: posts, users: usersByID),
                accountHandle: account.handle,
                draft: Binding(get: { thread.draft }, set: { thread.draft = $0 }),
                isUpdating: isUpdating,
                onReply: { text, images, replyToID in try await sync.reply(text, images: images, to: replyToID, in: conversationID, from: account.id) },
                onDelete: onDelete
            )
            .task(id: conversationID) {
                isUpdating = true
                do {
                    try await sync.refreshThread(account.id, conversationID)
                } catch where Task.isCancelled {
                    // Leaving the thread (another thread, another account, or closing the window)
                    // stops its update. That's expected, not an error.
                    Log.info("sync", "Thread \(conversationID): update stopped, thread was closed")
                } catch {
                    onError(error)
                }
                isUpdating = false
            }
        }
    }
}
