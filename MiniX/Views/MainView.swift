import AuthenticationServices
import SwiftUI

/*
 * The app's main window: Mail-style three columns.
 * Accounts on the left, the selected account's conversations in the middle, and
 * either the open thread or the new-post box on the right. Owns the selection
 * state and wires the plain views to the account store (real X accounts) and
 * the sample store (conversations, until mentions are synced).
 */

struct MainView: View {
    @State private var accountStore = AccountStore()
    @State private var store = SampleStore()
    @State private var selectedAccountID: String?
    /// Each account remembers what was open in it, like Mail remembers per mailbox.
    @State private var selectionByAccount: [String: ConversationSelection] = [:]
    @State private var errorMessage: String?
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession

    private var account: Account? {
        accountStore.accounts.first { $0.id == selectedAccountID }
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
                accounts: accountStore.accounts,
                unreadCounts: Dictionary(uniqueKeysWithValues: accountStore.accounts.map { ($0.id, store.unreadCount(for: $0.id)) }),
                selection: $selectedAccountID,
                onAddAccount: addAccount,
                onSignOut: signOut
            )
            .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 300)
        } content: {
            Group {
                if let account {
                    ConversationList(
                        conversations: store.conversations(for: account.id),
                        newPostDraft: draft(for: account, .newPost).wrappedValue,
                        accountHandle: account.handle,
                        selection: selection
                    )
                    .navigationTitle("Mentions")
                    .navigationSubtitle("@\(account.handle)")
                    .toolbar {
                        Button("Refresh", systemImage: "arrow.clockwise") {} // Step 3: runs the sync.
                            .keyboardShortcut("r")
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
        .onAppear {
            if selectedAccountID == nil { selectedAccountID = accountStore.accounts.first?.id }
        }
        .alert("Something went wrong", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @ViewBuilder
    private func detail(for account: Account) -> some View {
        let current = selection.wrappedValue ?? .newPost
        switch current {
        case .newPost:
            NewPostView(accountHandle: account.handle, draft: draft(for: account, .newPost)) { text in
                _ = try await accountStore.client(for: account.id).createPost(text: text)
            }
            .id(account.id)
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

    private func addAccount() {
        Task {
            do {
                let account = try await accountStore.signIn(using: webAuthenticationSession)
                selectedAccountID = account.id
            } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
                // Closing the sign-in window isn't an error.
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func signOut(_ account: Account) {
        do {
            try accountStore.signOut(account.id)
            if selectedAccountID == account.id { selectedAccountID = accountStore.accounts.first?.id }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    MainView()
        .frame(width: 1200, height: 760)
}
