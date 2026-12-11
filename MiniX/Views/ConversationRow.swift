import SwiftUI

/*
 * One conversation in the middle column: unread dot, avatar, name, time and a
 * two-line preview of the latest post. Unread conversations get a bold name.
 */

struct ConversationRow: View {
    let conversation: Conversation

    private var snippet: String {
        let last = conversation.lastPost
        return last.isMine ? "You: \(last.text)" : last.text
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(conversation.isUnread ? Color.accentColor : .clear)
                .frame(width: 8, height: 8)
                .padding(.top, 14)
                .accessibilityLabel(conversation.isUnread ? "Unread" : "")
            Avatar(name: conversation.person.name, handle: conversation.person.handle)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(conversation.person.name)
                        .fontWeight(conversation.isUnread ? .bold : .medium)
                        .lineLimit(1)
                    Spacer()
                    Text(conversation.lastPost.date.shortAgo)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(snippet)
                    .foregroundStyle(conversation.isUnread ? .primary : .secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 6)
    }
}

#Preview {
    List(SampleStore().conversations(for: "vojto")) { conversation in
        ConversationRow(conversation: conversation)
    }
    .frame(width: 340, height: 400)
}
