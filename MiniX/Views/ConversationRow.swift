import SwiftUI

/*
 * One conversation in the middle column: unread dot, avatar, name, time and a
 * two-line preview of the latest post. Unread conversations get a bold name.
 * Threads you started also show your post's numbers (likes, replies…).
 */

struct ConversationRow: View {
    let conversation: Conversation

    private var snippet: String {
        guard let last = conversation.lastPost else { return "" }
        let text = last.text.isEmpty && !last.media.isEmpty ? "Photo" : last.text
        return last.isMine ? "You: \(text)" : text
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(conversation.isUnread ? Color.accentColor : .clear)
                .frame(width: 8, height: 8)
                .padding(.top, 14)
                .accessibilityLabel(conversation.isUnread ? "Unread" : "")
            Avatar(name: conversation.person.name, handle: conversation.person.handle, imageURL: conversation.person.avatarURL)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(conversation.person.name)
                        .fontWeight(conversation.isUnread ? .bold : .medium)
                        .lineLimit(1)
                    Spacer()
                    if let date = conversation.lastPost?.date {
                        Text(date.shortAgo)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(snippet)
                    .foregroundStyle(conversation.isUnread ? .primary : .secondary)
                    .lineLimit(2)
                if let root = conversation.myRootPost {
                    PostStatsRow(stats: root.stats)
                        .padding(.top, 2)
                }
            }
        }
        .padding(.vertical, 6)
    }
}

#Preview {
    List(SampleData.conversations) { conversation in
        ConversationRow(conversation: conversation)
    }
    .frame(width: 340, height: 300)
}
