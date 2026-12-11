import Foundation
import SwiftData

/*
 * An X user we've seen as the author of a saved post: name, @handle and picture.
 * Kept separately so each post only stores the author's ID.
 */

@Model final class StoredUser {
    @Attribute(.unique) var id: String
    var name: String
    var handle: String
    var avatarURL: URL?

    init(id: String, name: String, handle: String, avatarURL: URL?) {
        self.id = id
        self.name = name
        self.handle = handle
        self.avatarURL = avatarURL
    }
}
