import SwiftUI

/*
 * Round avatar for accounts and post authors.
 * Shows initials on a color picked from the handle, so the same person always gets the
 * same color. With an imageURL it shows the X profile picture, and initials until it loads.
 */

struct Avatar: View {
    let name: String
    let handle: String
    var imageURL: URL? = nil
    var size: CGFloat = 36

    private static let colors: [Color] = [
        Color(red: 0.23, green: 0.29, blue: 0.77),
        Color(red: 0.14, green: 0.54, blue: 0.24),
        Color(red: 0.71, green: 0.25, blue: 0.06),
        Color(red: 0.54, green: 0.27, blue: 0.67),
        Color(red: 0.00, green: 0.40, blue: 0.80),
        Color(red: 0.11, green: 0.44, blue: 0.48),
        Color(red: 0.63, green: 0.35, blue: 0.00)
    ]

    private var initials: String {
        let words = name.split(separator: " ").prefix(2)
        return words.compactMap(\.first).map(String.init).joined().uppercased()
    }

    private var color: Color {
        // FNV-1a over the handle, not hashValue: hashValue changes on every launch.
        // A plain sum of letters put short handles like "vojto" and "studio" on the same color.
        let hash = handle.utf8.reduce(UInt32(2166136261)) { ($0 ^ UInt32($1)) &* 16777619 }
        return Self.colors[Int(hash % UInt32(Self.colors.count))]
    }

    var body: some View {
        AsyncImage(url: imageURL) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            color.overlay {
                Text(initials)
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        // A faint ring, so pictures with a white background don't melt into the page.
        .overlay { Circle().strokeBorder(.primary.opacity(0.12), lineWidth: 1) }
        .accessibilityHidden(true)
    }
}

#Preview {
    HStack {
        Avatar(name: "Alice Chen", handle: "alicechen")
        Avatar(name: "Vojto", handle: "vojto", size: 28)
    }
    .padding()
}
