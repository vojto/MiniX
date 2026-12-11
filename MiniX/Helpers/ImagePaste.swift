#if os(macOS)
import AppKit
import UniformTypeIdentifiers

/*
 * Reads an image from the clipboard for ⌘V in the composer. The text box only pastes
 * text, so the composer asks here first.
 *
 * Text wins: when the clipboard holds real text, this returns nil and ⌘V pastes it.
 * An image copied in a browser often comes with its web address as text; that still
 * counts as an image. Copied image files from Finder work too.
 */

enum ImagePaste {
    static func imageData(from pasteboard: NSPasteboard = .general) -> Data? {
        if let text = pasteboard.string(forType: .string), !isWebAddress(text) {
            return nil
        }
        let fileURLs = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        if let file = fileURLs.first(where: { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true }) {
            return try? Data(contentsOf: file)
        }
        for type in [NSPasteboard.PasteboardType.png, .tiff, NSPasteboard.PasteboardType(UTType.jpeg.identifier), NSPasteboard.PasteboardType(UTType.gif.identifier)] {
            if let data = pasteboard.data(forType: type) { return data }
        }
        return nil
    }

    private static func isWebAddress(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.contains(" ") && (trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://"))
    }
}
#endif
