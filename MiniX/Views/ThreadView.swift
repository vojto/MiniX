import SwiftUI

/*
 * Right column when a conversation is selected: every post in the thread,
 * oldest at the top, with the reply box pinned to the bottom.
 */

struct ThreadView: View {
    let conversation: Conversation
    let accountHandle: String
    @Binding var draft: String
    var isUpdating = false
    /// Called with the text, the attached images and the ID of the post being replied to.
    let onReply: (String, [PostImage], String) async throws -> Void

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(conversation.posts) { post in
                    PostRow(post: post)
                    Divider()
                }
            }
            .padding(.horizontal, 28)
        }
        .defaultScrollAnchor(.bottom)
        .safeAreaInset(edge: .bottom) {
            ComposerBox(
                text: $draft,
                placeholder: "Reply to @\(conversation.replyTarget?.author.handle ?? conversation.person.handle)",
                caption: "Replying as @\(accountHandle)",
                buttonTitle: "Reply",
                onSend: { text, images in try await onReply(text, images, conversation.replyTarget?.id ?? conversation.id) }
            )
        }
        .toolbar {
            if isUpdating {
                ProgressView().controlSize(.small)
            }
        }
        .navigationTitle(conversation.person.name)
        .navigationSubtitle("@\(conversation.person.handle)")
    }
}

#Preview {
    NavigationStack {
        ThreadView(conversation: SampleData.conversations[0], accountHandle: "vojto", draft: .constant(""), onReply: { _, _, _ in })
    }
    .frame(width: 700, height: 600)
}
