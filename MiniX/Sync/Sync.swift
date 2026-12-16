import Foundation
import SwiftData

/*
 * The only code that talks to X about posts. It writes what X returns into the
 * local database, and the screens update from there.
 *
 * - refresh: new mentions and new own posts since last time (cheap when nothing is new).
 * - refreshThread: when a thread is opened, its new replies and fresh like counts,
 *   at most once per 5 minutes per thread.
 * - post / reply: send to X, then save the new post right away.
 * - archive: hides one thread, or all of an account's; new activity brings one back.
 *
 * Thread rules: a mention always gets a thread, and so does every conversation you posted
 * in, including your replies to other people's posts. The thread starts with their post.
 */

struct Sync {
    let context: ModelContext
    let accountStore: AccountStore

    static let threadRefreshInterval: TimeInterval = 5 * 60
    /// X's search only reaches 7 days back; stay a little inside that for since_id.
    static let searchWindow: TimeInterval = 6.5 * 24 * 3600

    // MARK: Refresh

    func refresh(_ accountID: String) async throws {
        let client = try await accountStore.client(for: accountID)
        let state = try accountState(accountID)
        let isFirstSync = !state.hasSynced
        let started = Date.now
        var newThreads = 0, markedUnread = 0

        let mentions = try await client.mentions(of: accountID, since: state.newestMentionID)
        try save(mentions)
        for post in mentions.posts {
            if try existingThread(accountID, post.conversation_id) == nil { newThreads += 1 }
            let thread = try thread(accountID, post.conversation_id, createAt: post.created_at)
            thread.lastActivityAt = max(thread.lastActivityAt, post.created_at)
            thread.isArchived = false
            if !isFirstSync && !thread.isUnread { thread.isUnread = true; markedUnread += 1 }
        }
        if let newest = mentions.meta?.newest_id { state.newestMentionID = newest }

        let own = try await client.posts(by: accountID, since: state.newestOwnPostID)
        try save(own)
        if let newest = own.meta?.newest_id { state.newestOwnPostID = newest }
        newThreads += try addThreadsForOwnPosts(accountID)
        for post in own.posts {
            if let thread = try existingThread(accountID, post.conversation_id) {
                thread.lastActivityAt = max(thread.lastActivityAt, post.created_at)
                thread.isArchived = false
            }
        }

        try context.save()
        if !isFirstSync {
            let handle = accountStore.accounts.first { $0.id == accountID }?.handle ?? accountID
            Notifier.notify(newPosts: mentions.posts.filter { $0.author_id != accountID }, users: mentions.users, accountHandle: handle)
        }
        Log.info("sync", "Refreshed \(accountID)\(isFirstSync ? " (first sync)" : ""): \(mentions.posts.count) new mention(s), \(own.posts.count) new own post(s), \(newThreads) new thread(s), \(markedUnread) marked unread, in \(Int(Date.now.timeIntervalSince(started) * 1000)) ms")
    }

    func refreshThread(_ accountID: String, _ conversationID: String) async throws {
        guard let thread = try existingThread(accountID, conversationID) else {
            Log.error("sync", "Opened thread \(conversationID) but it isn't in the database")
            return
        }
        if let last = thread.lastFetchedAt, Date.now.timeIntervalSince(last) < Self.threadRefreshInterval {
            Log.info("sync", "Thread \(conversationID): skipped, updated \(Int(Date.now.timeIntervalSince(last))) s ago")
            return
        }

        let client = try await accountStore.client(for: accountID)
        let posts = try context.fetch(FetchDescriptor<StoredPost>(
            predicate: #Predicate { $0.conversationID == conversationID },
            sortBy: [SortDescriptor(\.createdAt)]
        ))

        guard let handle = accountStore.accounts.first(where: { $0.id == accountID })?.handle, !handle.isEmpty else {
            throw XAuth.Failure(message: "Missing account handle. Sign in again to refresh this thread.")
        }

        // Put the root first so the 100-ID lookup limit never drops it.
        let ownReplies = posts.filter { !$0.isRoot && $0.authorID == accountID }
        let ids = [conversationID] + ownReplies.suffix(99).map(\.id)
        let refreshed = try await client.lookup(ids)
        try save(refreshed)

        // Only fetch the whole conversation when we know this account started it.
        let starter = posts.first { $0.isRoot }?.authorID
            ?? refreshed.posts.first { $0.id == conversationID }?.author_id
        let ownThread = starter == accountID
        let newest = posts.last
        let sinceID = newest.flatMap { Date.now.timeIntervalSince($0.createdAt) < Self.searchWindow ? $0.id : nil }
        let replies = try await client.thread(conversationID, involving: ownThread ? nil : handle, since: sinceID)
        try save(replies)

        // The thread sits in the list by its newest post in your part of it, so strangers
        // chatting elsewhere in a big thread don't keep pushing it to the top.
        let all = try context.fetch(FetchDescriptor<StoredPost>(
            predicate: #Predicate { $0.conversationID == conversationID },
            sortBy: [SortDescriptor(\.createdAt)]
        ))
        if let latest = ThreadBranch.posts(all, accountID: accountID, handle: handle).last?.createdAt {
            thread.lastActivityAt = latest
        }
        thread.lastFetchedAt = .now
        try context.save()
        Log.info("sync", "Thread \(conversationID): \(posts.count) post(s) before, \(replies.posts.count) from search (\(ownThread ? "whole thread" : "account only"), since_id \(sinceID == nil ? "not used" : "used")), \(ids.count) number(s) refreshed")
    }

    // MARK: Sending

    /// Posts something new and adds it to the list as a thread of its own.
    func post(_ text: String, images: [PostImage] = [], from accountID: String) async throws {
        let client = try await accountStore.client(for: accountID)
        let id = try await client.createPost(text: text, mediaIDs: try await upload(images, with: client))
        context.insert(StoredPost(id: id, conversationID: id, authorID: accountID, text: text, createdAt: .now, replyToID: nil))
        _ = try thread(accountID, id, createAt: .now)
        try context.save()
        Log.info("sync", "Posted \(id) from \(accountID), \(text.count) chars, \(images.count) image(s)")
    }

    /// Replies to one post in a thread. The thread screen picks which post (Conversation.replyTarget).
    func reply(_ text: String, images: [PostImage] = [], to replyTo: String, in conversationID: String, from accountID: String) async throws {
        let client = try await accountStore.client(for: accountID)
        let id = try await client.createPost(text: text, replyTo: replyTo, mediaIDs: try await upload(images, with: client))
        context.insert(StoredPost(id: id, conversationID: conversationID, authorID: accountID, text: text, createdAt: .now, replyToID: replyTo))
        try existingThread(accountID, conversationID)?.lastActivityAt = .now
        try context.save()
        Log.info("sync", "Replied \(id) to \(replyTo) in thread \(conversationID) from \(accountID), \(text.count) chars, \(images.count) image(s)")
    }

    /// Uploads images one by one, in order, and returns their IDs for the post.
    private func upload(_ images: [PostImage], with client: XClient) async throws -> [String] {
        var ids: [String] = []
        for image in images {
            ids.append(try await client.uploadImage(image.data))
            Log.info("sync", "Uploaded image \(ids.count) of \(images.count), \(image.data.count / 1024) KB")
        }
        return ids
    }

    /// Deletes one of your posts on X, then here. Deleting a thread's first post removes the
    /// thread from your list too; other people's replies stay on X.
    func deletePost(_ postID: String, in conversationID: String, from accountID: String) async throws {
        try await accountStore.client(for: accountID).deletePost(postID)
        if postID == conversationID, let thread = try existingThread(accountID, conversationID) {
            context.delete(thread)
        }
        try context.delete(model: StoredPost.self, where: #Predicate { $0.id == postID })
        try context.save()
        Log.info("sync", "Deleted post \(postID)\(postID == conversationID ? " and its thread" : "") for \(accountID)")
    }

    // MARK: Accounts

    /// Hides one thread, or with no conversationID all of an account's threads (a clean list).
    /// Nothing changes on X.
    func archive(_ accountID: String, only conversationID: String? = nil) throws {
        let threads = try context.fetch(FetchDescriptor<StoredThread>(predicate: #Predicate { $0.accountID == accountID && !$0.isArchived }))
            .filter { conversationID == nil || $0.conversationID == conversationID }
        for thread in threads {
            thread.isArchived = true
            thread.isUnread = false
        }
        try context.save()
        Log.info("sync", "Archived \(threads.count) thread(s) for \(accountID)")
    }

    /// Removes an account's threads and refresh state. Posts stay: other accounts may show them.
    func forget(_ accountID: String) throws {
        try context.delete(model: StoredThread.self, where: #Predicate { $0.accountID == accountID })
        try context.delete(model: AccountState.self, where: #Predicate { $0.accountID == accountID })
        try context.save()
    }

    func accountState(_ accountID: String) throws -> AccountState {
        if let state = try context.fetch(FetchDescriptor<AccountState>(predicate: #Predicate { $0.accountID == accountID })).first {
            return state
        }
        let state = AccountState(accountID: accountID)
        context.insert(state)
        return state
    }

    // MARK: Saving

    /// Inserts or updates every post and user in a timeline. Edits replace the text,
    /// and the like/reply numbers are always the latest X sent.
    private func save(_ timeline: XTimeline) throws {
        let users = timeline.users
        let userIDs = users.map(\.id)
        var storedUsers = Dictionary(
            try context.fetch(FetchDescriptor<StoredUser>(predicate: #Predicate { userIDs.contains($0.id) })).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        for user in users {
            if let stored = storedUsers[user.id] {
                stored.name = user.name
                stored.handle = user.username
                stored.avatarURL = user.avatarURL
            } else {
                let stored = StoredUser(id: user.id, name: user.name, handle: user.username, avatarURL: user.avatarURL)
                context.insert(stored)
                storedUsers[user.id] = stored
            }
        }

        let posts = timeline.allPosts
        let postIDs = posts.map(\.id)
        var storedPosts = Dictionary(
            try context.fetch(FetchDescriptor<StoredPost>(predicate: #Predicate { postIDs.contains($0.id) })).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        for post in posts {
            let stored = storedPosts[post.id] ?? {
                let new = StoredPost(id: post.id, conversationID: post.conversation_id, authorID: post.author_id, text: post.readableText, createdAt: post.created_at, replyToID: post.replyToID)
                context.insert(new)
                storedPosts[post.id] = new
                return new
            }()
            stored.text = post.readableText
            if let media = timeline.media(of: post) { stored.media = media }
            if let metrics = post.public_metrics {
                stored.likeCount = metrics.like_count
                stored.repostCount = metrics.retweet_count
                stored.replyCount = metrics.reply_count
                stored.quoteCount = metrics.quote_count
                stored.viewCount = metrics.impression_count ?? stored.viewCount
            }
        }
    }

    /// Gives every conversation you posted in a thread. Works from the saved posts, so replies
    /// saved before replies got threads show up too. Returns how many threads it added.
    private func addThreadsForOwnPosts(_ accountID: String) throws -> Int {
        let posts = try context.fetch(FetchDescriptor<StoredPost>(predicate: #Predicate { $0.authorID == accountID }))
        let threads = try context.fetch(FetchDescriptor<StoredThread>(predicate: #Predicate { $0.accountID == accountID }))
        let hasThread = Set(threads.map(\.conversationID))
        let missing = Dictionary(grouping: posts.filter { !hasThread.contains($0.conversationID) }, by: \.conversationID)
        for (conversationID, posts) in missing {
            let latest = posts.map(\.createdAt).max() ?? .now
            context.insert(StoredThread(accountID: accountID, conversationID: conversationID, lastActivityAt: latest))
        }
        return missing.count
    }

    private func existingThread(_ accountID: String, _ conversationID: String) throws -> StoredThread? {
        let key = StoredThread.key(accountID: accountID, conversationID: conversationID)
        return try context.fetch(FetchDescriptor<StoredThread>(predicate: #Predicate { $0.key == key })).first
    }

    private func thread(_ accountID: String, _ conversationID: String, createAt date: Date) throws -> StoredThread {
        if let existing = try existingThread(accountID, conversationID) { return existing }
        let thread = StoredThread(accountID: accountID, conversationID: conversationID, lastActivityAt: date)
        context.insert(thread)
        return thread
    }
}
