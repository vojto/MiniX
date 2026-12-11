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

    var body: some View {
        List(selection: $selection) {
            NewPostRow(draft: newPostDraft)
                .tag(ConversationSelection.newPost)

            Section {
                ForEach(conversations) { conversation in
                    ConversationRow(conversation: conversation)
                        .tag(ConversationSelection.conversation(conversation.id))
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
        }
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
