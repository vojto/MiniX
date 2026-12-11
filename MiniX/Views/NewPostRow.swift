import SwiftUI

/*
 * The pinned first row of the conversation list. Selecting it opens the new-post box.
 * Shows the unsent draft, if there is one, so you can see a post is waiting.
 */

struct NewPostRow: View {
    let draft: String

    private var preview: String {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Write something new" : "Draft: \(trimmed)"
    }

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(.tint)
                .frame(width: 36, height: 36)
                .overlay {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("New Post").fontWeight(.semibold)
                Text(preview)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 6)
        .padding(.leading, 14)
    }
}

#Preview {
    List {
        NewPostRow(draft: "")
        NewPostRow(draft: "Shipping the new build today")
    }
    .frame(width: 340, height: 200)
}
