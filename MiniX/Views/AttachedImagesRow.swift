import SwiftUI

/*
 * The images attached in the composer, as small rounded thumbnails.
 * Each has an × in its corner to remove it.
 */

struct AttachedImagesRow: View {
    let images: [PostImage]
    let onRemove: (PostImage.ID) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(images) { image in
                Image(decorative: image.preview, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 64, height: 64)
                    .clipShape(.rect(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.12)))
                    .overlay(alignment: .topTrailing) {
                        Button {
                            onRemove(image.id)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 16))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .black.opacity(0.6))
                        }
                        .buttonStyle(.plain)
                        .padding(3)
                        .accessibilityLabel("Remove image")
                    }
            }
        }
    }
}

#Preview {
    AttachedImagesRow(images: [], onRemove: { _ in })
        .padding()
}
