import SwiftUI

/*
 * One post inside an open conversation: avatar, name, handle, time and the full text.
 * Your own posts show "You" as the name.
 */

struct PostRow: View {
    let post: Post

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Avatar(name: post.author.name, handle: post.author.handle)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(post.isMine ? "You" : post.author.name).fontWeight(.semibold)
                    Text("@\(post.author.handle) · \(post.date.shortAgo)")
                        .foregroundStyle(.secondary)
                }
                .font(.callout)
                Text(post.text)
                    .font(.title3)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 14)
    }
}

#Preview {
    PostRow(post: SampleStore().conversations[0].posts[0])
        .padding()
        .frame(width: 600)
}
