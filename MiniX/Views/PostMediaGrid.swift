import SwiftUI

/*
 * A post's pictures under its text, with rounded corners like on X.
 * One picture keeps its shape (up to 360 pt tall); two or more sit in a 2-column grid.
 * Videos and GIFs show their preview with a play badge. Clicking opens the post on X.
 */

struct PostMediaGrid: View {
    let media: [PostMedia]
    let postLink: URL

    @Environment(\.openURL) private var openURL

    var body: some View {
        if media.count == 1, let item = media.first {
            tile(item)
                .aspectRatio(ratio(item), contentMode: .fit)
                .frame(maxWidth: 520, maxHeight: 360, alignment: .leading)
        } else {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                ForEach(media, id: \.url) { item in
                    tile(item).frame(height: 180)
                }
            }
            .frame(maxWidth: 520)
        }
    }

    private func tile(_ item: PostMedia) -> some View {
        Color.secondary.opacity(0.1)
            .overlay {
                AsyncImage(url: item.url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ProgressView().controlSize(.small)
                }
            }
            .overlay {
                if item.isVideo {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 40))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .black.opacity(0.5))
                }
            }
            .clipShape(.rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.12)))
            .contentShape(.rect)
            .onTapGesture { openURL(postLink) }
            .accessibilityLabel(item.isVideo ? "Video" : "Picture")
    }

    private func ratio(_ item: PostMedia) -> CGFloat {
        guard let width = item.width, let height = item.height, width > 0, height > 0 else { return 4 / 3 }
        return CGFloat(width) / CGFloat(height)
    }
}

#Preview {
    PostMediaGrid(
        media: [PostMedia(url: URL(string: "https://example.com/a.jpg")!, isVideo: false, width: 1200, height: 800)],
        postLink: URL(string: "https://x.com")!
    )
    .padding()
}
