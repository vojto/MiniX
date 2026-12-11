import SwiftUI

/*
 * Middle column: the pinned "New Post" row, then the account's conversations, newest first.
 * Selecting a row decides what the right column shows. Pure view: ThreadListScreen feeds it.
 */

struct ConversationList: View {
    let conversations: [Conversation]
    let newPostDraft: String
    let accountHandle: String
    @Binding var selection: ConversationSelection?
    /// Called after you confirm deleting a thread you started, with its ID (= its first post's ID).
    var onDelete: (String) -> Void = { _ in }
    /// Called with a thread's ID to hide it from the list until there's something new in it.
    var onArchive: (String) -> Void = { _ in }

    @State private var threadToDelete: Conversation?
    @Environment(\.openURL) private var openURL

    var body: some View {
        List(selection: $selection) {
            NewPostRow(draft: newPostDraft)
                .tag(ConversationSelection.newPost)
                .listRowSeparator(.hidden)

            ForEach(conversations) { conversation in
                ConversationRow(conversation: conversation)
                    .tag(ConversationSelection.conversation(conversation.id))
                    .contextMenu { menu(for: conversation) }
            }
            if conversations.isEmpty {
                Text("Nothing here yet. Mentions of @\(accountHandle) and your own posts show up here.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 24)
                    .selectionDisabled()
            }
        }
        .confirmationDialog(
            "Delete this thread's first post from X?",
            isPresented: .constant(threadToDelete != nil),
            presenting: threadToDelete
        ) { conversation in
            Button("Delete", role: .destructive) { onDelete(conversation.id); threadToDelete = nil }
            Button("Cancel", role: .cancel) { threadToDelete = nil }
        } message: { conversation in
            Text("\"\(conversation.myRootPost?.text.prefix(80) ?? "")\" will be deleted on X and the thread leaves your list. Replies by others stay on X. This can't be undone.")
        }
    }

    /// Archive works for any thread. Delete works only for threads you started: their first
    /// post is yours to delete.
    @ViewBuilder
    private func menu(for conversation: Conversation) -> some View {
        let link = conversation.posts.first { $0.id == conversation.id }?.link
        Button("Open on X") { if let link { openURL(link) } }
            .disabled(link == nil)
        Button("Copy Link") { if let link { Clipboard.copy(link.absoluteString) } }
            .disabled(link == nil)
        Divider()
        Button("Archive") { onArchive(conversation.id) }
        Divider()
        Button("Delete Thread…", role: .destructive) { threadToDelete = conversation }
            .disabled(conversation.myRootPost == nil)
    }
}

#Preview {
    ConversationList(
        conversations: SampleData.conversations,
        newPostDraft: "",
        accountHandle: "vojto",
        selection: .constant(.newPost)
    )
    .frame(width: 340, height: 500)
}
