import AuthenticationServices
import SwiftData
import SwiftUI

/*
 * The app's main window: Mail-style three columns.
 * Accounts on the left, the selected account's threads in the middle, and either the
 * open thread or the new-post box on the right. Owns selection, refresh and sign-in;
 * the columns read their data from the database through ThreadListScreen and ThreadScreen.
 * Refresh runs at launch, after signing in, and on ⌘R. Never on a timer: X charges per read.
 */

struct MainView: View {
    @State private var accountStore = AccountStore()
    @State private var selectedAccountID: String?
    /// Each account remembers what was open in it, like Mail remembers per mailbox.
    @State private var selectionByAccount: [String: ConversationSelection] = [:]
    @State private var isRefreshing = false
    @State private var errorMessage: String?

    @Query private var threads: [StoredThread]
    @Query private var states: [AccountState]
    @Environment(\.modelContext) private var context
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession

    private var sync: Sync { Sync(context: context, accountStore: accountStore) }

    private var account: Account? {
        accountStore.accounts.first { $0.id == selectedAccountID }
    }

    private var unreadCounts: [String: Int] {
        threads.filter(\.isUnread).reduce(into: [:]) { counts, thread in counts[thread.accountID, default: 0] += 1 }
    }

    private var selection: Binding<ConversationSelection?> {
        Binding(
            get: { selectedAccountID.flatMap { selectionByAccount[$0] } ?? .newPost },
            set: { newValue in
                guard let accountID = selectedAccountID else { return }
                selectionByAccount[accountID] = newValue
                switch newValue {
                case .conversation(let conversationID):
                    Log.info("ui", "Opened thread \(conversationID)")
                    markRead(accountID, conversationID)
                case .newPost:
                    Log.info("ui", "Opened New Post")
                case nil:
                    break
                }
            }
        )
    }

    var body: some View {
        NavigationSplitView {
            AccountsSidebar(
                accounts: accountStore.accounts,
                unreadCounts: unreadCounts,
                selection: $selectedAccountID,
                onAddAccount: addAccount,
                onArchiveAll: { archive($0) },
                onSignOut: signOut
            )
            .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 300)
        } content: {
            Group {
                if let account {
                    ThreadListScreen(account: account, selection: selection) { conversationID in
                        delete(conversationID, in: conversationID, from: account)
                    } onArchive: { conversationID in
                        archive(account, only: conversationID)
                    }
                        .navigationTitle("Mentions")
                        .navigationSubtitle("@\(account.handle)")
                        .toolbar {
                            if isRefreshing {
                                ProgressView().controlSize(.small)
                            } else {
                                Button("Refresh", systemImage: "arrow.clockwise") { Task { await refreshAll() } }
                                    .keyboardShortcut("r")
                            }
                        }
                } else {
                    ContentUnavailableView {
                        Label("No Accounts", systemImage: "person.crop.circle.badge.plus")
                    } description: {
                        Text("Add your X account to post and see your mentions.")
                    } actions: {
                        Button("Add Account", action: addAccount)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 280, ideal: 340, max: 420)
        } detail: {
            if let account {
                detail(for: account)
            }
        }
        .onChange(of: selectedAccountID) {
            if let account { Log.info("ui", "Opened account @\(account.handle)") }
        }
        .onChange(of: unreadCounts.values.reduce(0, +), initial: true) { _, total in
            AppBadge.set(total)
        }
        .task {
            Notifier.requestPermission()
            if selectedAccountID == nil { selectedAccountID = accountStore.accounts.first?.id }
            await refreshAll()
        }
        .alert("Something went wrong", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @ViewBuilder
    private func detail(for account: Account) -> some View {
        switch selection.wrappedValue ?? .newPost {
        case .newPost:
            NewPostView(accountHandle: account.handle, draft: newPostDraft(for: account)) { text, images in
                try await sync.post(text, images: images, from: account.id)
            }
            .id(account.id)
        case .conversation(let conversationID):
            ThreadScreen(account: account, conversationID: conversationID, sync: sync) { postID in
                delete(postID, in: conversationID, from: account)
            } onError: { error in
                show("Couldn't update the thread: \(error.localizedDescription)")
            }
            .id("\(account.id)|\(conversationID)")
        }
    }

    private func newPostDraft(for account: Account) -> Binding<String> {
        Binding(
            get: { states.first { $0.accountID == account.id }?.newPostDraft ?? "" },
            set: { newValue in
                guard let state = try? sync.accountState(account.id) else { return }
                state.newPostDraft = newValue
            }
        )
    }

    /// Archives one thread, or all of the account's. If the open thread goes, New Post shows.
    private func archive(_ account: Account, only conversationID: String? = nil) {
        do {
            try sync.archive(account.id, only: conversationID)
            let wasOpen = conversationID.map { selectionByAccount[account.id] == .conversation($0) } ?? true
            if wasOpen {
                selectionByAccount[account.id] = .newPost
            }
        } catch {
            show("Couldn't archive: \(error.localizedDescription)")
        }
    }

    private func markRead(_ accountID: String, _ conversationID: String) {
        let key = StoredThread.key(accountID: accountID, conversationID: conversationID)
        guard let thread = threads.first(where: { $0.key == key }), thread.isUnread else { return }
        thread.isUnread = false
        try? context.save()
    }

    private func refreshAll() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        Log.info("ui", "Refreshing \(accountStore.accounts.count) account(s)")
        for account in accountStore.accounts {
            do {
                try await sync.refresh(account.id)
            } catch where Task.isCancelled {
                // Closing the window stops the launch refresh. That's expected, not an error,
                // and the accounts still to go would only be cancelled too.
                Log.info("sync", "Refresh stopped at @\(account.handle), window was closed")
                return
            } catch {
                show("Couldn't refresh @\(account.handle): \(error.localizedDescription)")
            }
        }
    }

    private func addAccount() {
        Task {
            do {
                let account = try await accountStore.signIn(using: webAuthenticationSession)
                selectedAccountID = account.id
                try await sync.refresh(account.id)
            } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
                Log.info("accounts", "Sign-in window closed without signing in")
            } catch {
                show("Couldn't add the account: \(error.localizedDescription)")
            }
        }
    }

    private func signOut(_ account: Account) {
        do {
            try accountStore.signOut(account.id)
            try sync.forget(account.id)
            if selectedAccountID == account.id { selectedAccountID = accountStore.accounts.first?.id }
        } catch {
            show("Couldn't sign out: \(error.localizedDescription)")
        }
    }

    /// Deletes one of your posts. If it started the open thread, the thread is gone, so New Post shows.
    private func delete(_ postID: String, in conversationID: String, from account: Account) {
        Task {
            do {
                try await sync.deletePost(postID, in: conversationID, from: account.id)
                if postID == conversationID, selectionByAccount[account.id] == .conversation(conversationID) {
                    selectionByAccount[account.id] = .newPost
                }
            } catch {
                show("Couldn't delete the post: \(error.localizedDescription)")
            }
        }
    }

    /// Shows an error alert and writes it to the log, so the daily log review sees what users saw.
    private func show(_ message: String) {
        Log.error("ui", "Alert: \(message)")
        errorMessage = message
    }
}
