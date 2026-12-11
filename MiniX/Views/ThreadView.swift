import SwiftUI

/*
 * Right column when a conversation is selected: every post in the thread,
 * oldest at the top, with the reply box pinned to the bottom.
 */

struct ThreadView: View {
    let conversation: Conversation
    let accountHandle: String
    @Binding var draft: String
    let onReply: () -> Void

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
                placeholder: "Reply to @\(conversation.person.handle)",
                caption: "Replying as @\(accountHandle)",
                buttonTitle: "Reply",
                onSend: onReply
            )
        }
        .navigationTitle(conversation.person.name)
        .navigationSubtitle("@\(conversation.person.handle) mentioned @\(accountHandle)")
    }
}

#Preview {
    NavigationStack {
        ThreadView(conversation: SampleStore().conversations[0], accountHandle: "vojto", draft: .constant(""), onReply: {})
    }
    .frame(width: 700, height: 600)
}
