import SwiftUI

/*
 * Right column when "New Post" is selected: empty space with the same small composer
 * box at the bottom as replies. After posting, a short "Posted from @…" note appears.
 */

struct NewPostView: View {
    let accountHandle: String
    @Binding var draft: String
    let onPost: () -> Void

    @State private var postedNote: String?

    var body: some View {
        VStack {
            Spacer()
            if let postedNote {
                Label(postedNote, systemImage: "checkmark.circle.fill")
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
                onSend: post
            )
        }
        .navigationTitle("New Post")
        .navigationSubtitle("Posting as @\(accountHandle)")
    }

    private func post() {
        onPost()
        withAnimation { postedNote = "Posted from @\(accountHandle)" }
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            withAnimation { postedNote = nil }
        }
    }
}

#Preview {
    NavigationStack {
        NewPostView(accountHandle: "vojto", draft: .constant(""), onPost: {})
    }
    .frame(width: 700, height: 600)
}
