import SwiftUI

/*
 * One post inside an open conversation: avatar, name, handle, time, the full text (with
 * clickable links), its pictures, and its numbers (replies, reposts, likes, views). Your own posts show
 * "You" as the name. Right-click: open on X, copy the link, or delete it (yours only).
 */

struct PostRow: View {
    let post: Post
    var onDelete: () -> Void = {}

    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Avatar(name: post.author.name, handle: post.author.handle, imageURL: post.author.avatarURL)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(post.isMine ? "You" : post.author.name).fontWeight(.semibold)
                    Text("@\(post.author.handle) · \(post.date.shortAgo)")
                        .foregroundStyle(.secondary)
                }
                .font(.callout)
                if !post.text.isEmpty {
                    Text(LinkedText.attributed(post.text))
                        .font(.title3)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !post.media.isEmpty {
                    PostMediaGrid(media: post.media, postLink: post.link)
                        .padding(.top, 4)
                }
                PostStatsRow(stats: post.stats)
                    .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 14)
        .contentShape(.rect)
        .contextMenu {
            Button("Open on X") { openURL(post.link) }
            Button("Copy Link") { Clipboard.copy(post.link.absoluteString) }
            Divider()
            Button("Delete Post…", role: .destructive, action: onDelete)
                .disabled(!post.isMine)
        }
    }
}

#Preview {
    PostRow(post: SampleData.conversations[0].posts[0])
        .padding()
        .frame(width: 600)
}
