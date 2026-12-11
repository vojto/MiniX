#if os(macOS)
import AppKit
import UniformTypeIdentifiers

/*
 * Reads an image from the clipboard for ⌘V in the composer. The text box only pastes
 * text, so the composer asks here first.
 *
 * The clipboard can hold text and an image together (say, a post drafted elsewhere with
 * its picture). Then ⌘V should do both: attach the image and paste the text.
 * An image copied in a browser often comes with just its web address as text; that
 * text isn't worth pasting. Copied image files from Finder work too.
 */

enum ImagePaste {
    static func imageData(from pasteboard: NSPasteboard = .general) -> Data? {
        let fileURLs = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        if let file = fileURLs.first(where: { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true }) {
            return try? Data(contentsOf: file)
        }
        for type in [NSPasteboard.PasteboardType.png, .tiff, NSPasteboard.PasteboardType(UTType.jpeg.identifier), NSPasteboard.PasteboardType(UTType.gif.identifier)] {
            if let data = pasteboard.data(forType: type) { return data }
        }
        return nil
    }

    /// True when the clipboard has text worth pasting next to the image, not just a web address.
    static func hasText(in pasteboard: NSPasteboard = .general) -> Bool {
        guard let text = pasteboard.string(forType: .string) else { return false }
        return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isWebAddress(text)
    }

    private static func isWebAddress(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.contains(" ") && (trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://"))
    }
}
#endif
