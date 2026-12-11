import SwiftUI

/*
 * The app's main window: Mail-style three columns.
 * Accounts on the left, the selected account's conversations in the middle, and
 * either the open thread or the new-post box on the right. Owns the selection
 * state and wires the plain views to the data store (sample data for now).
 */

struct MainView: View {
    @State private var store = SampleStore()
    @State private var selectedAccountID: String? = "vojto"
    /// Each account remembers what was open in it, like Mail remembers per mailbox.
    @State private var selectionByAccount: [String: ConversationSelection] = [:]

    private var account: Account? {
        store.accounts.first { $0.id == selectedAccountID }
    }

    private var selection: Binding<ConversationSelection?> {
        Binding(
            get: { selectedAccountID.flatMap { selectionByAccount[$0] } ?? .newPost },
            set: { newValue in
                guard let id = selectedAccountID else { return }
                selectionByAccount[id] = newValue
                if case .conversation(let conversationID) = newValue {
                    store.markRead(conversationID)
                }
            }
        )
    }

    private func draft(for account: Account, _ selection: ConversationSelection) -> Binding<String> {
        let key = SampleStore.DraftKey(accountID: account.id, selection: selection)
        return Binding(
            get: { store.drafts[key] ?? "" },
            set: { store.drafts[key] = $0 }
        )
    }

    var body: some View {
        NavigationSplitView {
            AccountsSidebar(
                accounts: store.accounts,
                unreadCounts: Dictionary(uniqueKeysWithValues: store.accounts.map { ($0.id, store.unreadCount(for: $0.id)) }),
                selection: $selectedAccountID,
                onAddAccount: {} // Step 2: starts the X sign-in.
            )
            .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 300)
        } content: {
            if let account {
                ConversationList(
                    conversations: store.conversations(for: account.id),
                    newPostDraft: draft(for: account, .newPost).wrappedValue,
                    accountHandle: account.handle,
                    selection: selection
                )
                .navigationSplitViewColumnWidth(min: 280, ideal: 340, max: 420)
                .navigationTitle("Mentions")
                .navigationSubtitle("@\(account.handle)")
                .toolbar {
                    Button("Refresh", systemImage: "arrow.clockwise") {} // Step 3: runs the sync.
                        .keyboardShortcut("r")
                }
            }
        } detail: {
            if let account {
                detail(for: account)
            }
        }
    }

    @ViewBuilder
    private func detail(for account: Account) -> some View {
        let current = selection.wrappedValue ?? .newPost
        switch current {
        case .newPost:
            let draft = draft(for: account, .newPost)
            NewPostView(accountHandle: account.handle, draft: draft) {
                draft.wrappedValue = "" // Step 2: sends the post to X.
            }
        case .conversation(let id):
            if let conversation = store.conversations.first(where: { $0.id == id }) {
                let draft = draft(for: account, current)
                ThreadView(conversation: conversation, accountHandle: account.handle, draft: draft) {
                    store.reply(to: id, text: draft.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines), as: account)
                    draft.wrappedValue = ""
                }
                .id(id)
            }
        }
    }
}

#Preview {
    MainView()
        .frame(width: 1200, height: 760)
}
