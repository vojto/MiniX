import Foundation

/*
 * One picture or video attached to a post, as saved with it (StoredPost.media).
 * For videos and GIFs, url is the still preview X provides; the video itself plays on X.
 * width and height let the thread keep the picture's shape while it loads.
 */

nonisolated struct PostMedia: Codable, Hashable, Sendable {
    let url: URL
    let isVideo: Bool
    let width: Int?
    let height: Int?
}
