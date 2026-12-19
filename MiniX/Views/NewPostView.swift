import SwiftUI

/*
 * Right column when "New Post" is selected: empty space with the same small composer
 * box at the bottom as replies. After posting, "Posted from @…" shows for a moment.
 * The new post also appears in the conversation list as a thread of its own.
 */

struct NewPostView: View {
    let accountHandle: String
    @Binding var draft: String
    let onPost: (String, [PostImage]) async throws -> Void

    @State private var isPostedNoteVisible = false

    var body: some View {
        VStack {
            Spacer()
            if isPostedNoteVisible {
                Label("Posted from @\(accountHandle)", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .safeAreaInset(edge: .bottom) {
            ComposerBox(
                text: $draft,
                placeholder: "What's happening?",
                caption: "Posting as @\(accountHandle)",
                buttonTitle: "Post",
                onSend: onPost,
                onSent: showPostedNote
            )
        }
        // Here rather than in MainView's selection, so it also shows when archiving or
        // deleting the open thread switches to New Post.
        .onAppear { Log.info("ui", "Opened New Post") }
        .navigationTitle("New Post")
        .navigationSubtitle("Posting as @\(accountHandle)")
    }

    private func showPostedNote() {
        withAnimation { isPostedNoteVisible = true }
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            withAnimation { isPostedNoteVisible = false }
        }
    }
}

#Preview {
    NavigationStack {
        NewPostView(accountHandle: "vojto", draft: .constant(""), onPost: { _, _ in })
    }
    .frame(width: 700, height: 600)
}
