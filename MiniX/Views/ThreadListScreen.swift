import SwiftData
import SwiftUI

/*
 * Middle column, wired to the database: reads one account's threads, their posts and
 * authors, turns them into plain Conversations and hands them to ConversationList.
 * Updates by itself whenever Sync saves something.
 */

struct ThreadListScreen: View {
    let account: Account
    @Binding var selection: ConversationSelection?
    let onDelete: (String) -> Void
    let onArchive: (String) -> Void

    @Query private var threads: [StoredThread]
    @Query private var states: [AccountState]
    @Query(sort: \StoredPost.createdAt) private var posts: [StoredPost]
    @Query private var users: [StoredUser]

    init(account: Account, selection: Binding<ConversationSelection?>, onDelete: @escaping (String) -> Void, onArchive: @escaping (String) -> Void) {
        self.account = account
        _selection = selection
        self.onDelete = onDelete
        self.onArchive = onArchive
        let accountID = account.id
        _threads = Query(filter: #Predicate<StoredThread> { $0.accountID == accountID && !$0.isArchived }, sort: \.lastActivityAt, order: .reverse)
        _states = Query(filter: #Predicate<AccountState> { $0.accountID == accountID })
    }

    private var conversations: [Conversation] {
        let postsByThread = Dictionary(grouping: posts, by: \.conversationID)
        let usersByID = Dictionary(users.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return threads.map { Conversation(thread: $0, posts: postsByThread[$0.conversationID] ?? [], users: usersByID) }
    }

    var body: some View {
        ConversationList(
            conversations: conversations,
            newPostDraft: states.first?.newPostDraft ?? "",
            accountHandle: account.handle,
            selection: $selection,
            onDelete: onDelete,
            onArchive: onArchive
        )
    }
}
