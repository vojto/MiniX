import SwiftUI

/*
 * Right column when "New Post" is selected: empty space with the same small composer
 * box at the bottom as replies. Sends the post, then clears the draft and shows
 * "Posted from @…". If X refuses, the draft stays and the error is shown.
 */

struct NewPostView: View {
    let accountHandle: String
    @Binding var draft: String
    let onPost: (String) async throws -> Void

    @State private var postedNote: String?
    @State private var isSending = false
    @State private var errorMessage: String?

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
                isSending: isSending,
                onSend: post
            )
        }
        .navigationTitle("New Post")
        .navigationSubtitle("Posting as @\(accountHandle)")
        .alert("Couldn't post", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func post() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        isSending = true
        Task {
            do {
                try await onPost(text)
                isSending = false
                draft = ""
                withAnimation { postedNote = "Posted from @\(accountHandle)" }
                try? await Task.sleep(for: .seconds(2.5))
                withAnimation { postedNote = nil }
            } catch {
                isSending = false
                errorMessage = error.localizedDescription
            }
        }
    }
}

#Preview {
    NavigationStack {
        NewPostView(accountHandle: "vojto", draft: .constant(""), onPost: { _ in })
    }
    .frame(width: 700, height: 600)
}
