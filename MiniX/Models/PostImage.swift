import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/*
 * An image attached to a post or reply before it's sent: the bytes to upload, plus a
 * small preview for the composer. Not saved anywhere: it only lives in the open composer.
 *
 * X takes JPG, PNG, GIF and WEBP up to 5 MB. Those are uploaded as they are. Anything
 * else (a pasted screenshot comes as TIFF, iPhone photos as HEIC) becomes a PNG, or a
 * JPEG when the PNG is too big, shrunk until it fits.
 */

nonisolated struct PostImage: Identifiable, Sendable {
    let id = UUID()
    let data: Data
    let preview: CGImage

    static let maxBytes = 5_000_000
    /// X allows up to 4 images per post.
    static let maxCount = 4

    struct Failure: LocalizedError {
        let errorDescription: String?
    }

    private static let acceptedTypes: Set<String> = Set([UTType.jpeg, .png, .gif, .webP].map(\.identifier))

    init(data: Data) throws {
        guard
            let source = CGImageSourceCreateWithData(data as CFData, nil),
            let type = CGImageSourceGetType(source) as String?,
            let preview = Self.image(from: source, maxSide: 240)
        else {
            throw Failure(errorDescription: "That file isn't an image MiniX can read.")
        }
        self.preview = preview
        self.data = Self.acceptedTypes.contains(type) && data.count <= Self.maxBytes ? data : try Self.converted(source)
    }

    /// PNG keeps screenshots sharp. When that's over 5 MB, JPEG at smaller and smaller sizes.
    private static func converted(_ source: CGImageSource) throws -> Data {
        if let full = image(from: source, maxSide: nil), let png = encode(full, as: .png), png.count <= maxBytes {
            return png
        }
        for side in [4096, 3072, 2048, 1600] {
            if let image = image(from: source, maxSide: side), let jpeg = encode(image, as: .jpeg, quality: 0.85), jpeg.count <= maxBytes {
                return jpeg
            }
        }
        throw Failure(errorDescription: "That image is too big for X, even after shrinking it.")
    }

    /// The first frame, turned upright, at most maxSide pixels on its longer side (nil: full size).
    private static func image(from source: CGImageSource, maxSide: Int?) -> CGImage? {
        var options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        if let maxSide {
            options[kCGImageSourceThumbnailMaxPixelSize] = maxSide
        } else if let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let width = properties[kCGImagePropertyPixelWidth] as? Int,
                  let height = properties[kCGImagePropertyPixelHeight] as? Int {
            options[kCGImageSourceThumbnailMaxPixelSize] = max(width, height)
        }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private static func encode(_ image: CGImage, as type: UTType, quality: Double = 1) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
