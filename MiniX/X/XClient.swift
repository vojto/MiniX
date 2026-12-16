import Foundation

/*
 * Calls the X API for one signed-in account.
 * Get one from AccountStore.client(for:), which makes sure the token is fresh.
 * Each method is one API call; errors carry X's own message so they can be shown as-is.
 * Calls that return posts all return an XTimeline: the posts, plus the people and
 * parent posts they mention ("includes"), plus the newest ID for "only newer" next time.
 */

struct XUser: Decodable {
    let id: String
    let name: String
    let username: String
    let profile_image_url: String?

    /// X gives a tiny 48px "_normal" picture; "_bigger" is 73px, sharp at 36pt on Retina.
    var avatarURL: URL? {
        profile_image_url.flatMap { URL(string: $0.replacingOccurrences(of: "_normal.", with: "_bigger.")) }
    }
}

/// One post as X sends it. created_at has fractional seconds ("2026-12-11T08:26:43.000Z").
struct XPost: Decodable {
    struct Reference: Decodable {
        let type: String
        let id: String
    }
    struct Metrics: Decodable {
        let like_count: Int
        let retweet_count: Int
        let reply_count: Int
        let quote_count: Int
        let impression_count: Int?
    }

    let id: String
    let text: String
    let author_id: String
    let conversation_id: String
    let created_at: Date
    let referenced_tweets: [Reference]?
    let public_metrics: Metrics?
    let attachments: Attachments?
    let entities: Entities?

    struct Attachments: Decodable {
        let media_keys: [String]?
    }
    struct Entities: Decodable {
        struct Link: Decodable {
            let url: String
            let expanded_url: String?
            let media_key: String?
        }
        let urls: [Link]?
    }

    /// The text as people should read it. X swaps every web address for a short t.co link
    /// and adds one for attached pictures: "Look https://t.co/a https://t.co/b".
    /// This puts the real addresses back, drops the picture links (the pictures show
    /// under the text), and undoes X's &amp; &lt; &gt; escaping.
    var readableText: String {
        var result = text
        for link in entities?.urls ?? [] {
            result = result.replacingOccurrences(of: link.url, with: link.media_key == nil ? link.expanded_url ?? link.url : "")
        }
        result = result.replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var replyToID: String? { referenced_tweets?.first { $0.type == "replied_to" }?.id }
}

/// A picture, video or GIF. Photos have url; videos and GIFs have preview_image_url.
struct XMedia: Decodable {
    let media_key: String
    let type: String
    let url: String?
    let preview_image_url: String?
    let width: Int?
    let height: Int?
}

struct XTimeline: Decodable {
    struct Includes: Decodable {
        let users: [XUser]?
        let tweets: [XPost]?
        let media: [XMedia]?
    }
    struct Meta: Decodable {
        let newest_id: String?
    }

    let data: [XPost]?
    let includes: Includes?
    let meta: Meta?

    var posts: [XPost] { data ?? [] }
    var allPosts: [XPost] { posts + (includes?.tweets ?? []) }
    var users: [XUser] { includes?.users ?? [] }

    /// The post's pictures, in order. nil when X listed media for the post but didn't send it
    /// (it only does for the main posts, not for the parent posts in includes).
    func media(of post: XPost) -> [PostMedia]? {
        guard let keys = post.attachments?.media_keys, !keys.isEmpty else { return [] }
        let byKey = Dictionary((includes?.media ?? []).map { ($0.media_key, $0) }, uniquingKeysWith: { first, _ in first })
        let found = keys.compactMap { byKey[$0] }
        guard !found.isEmpty else { return nil }
        return found.compactMap { media in
            guard let link = media.url ?? media.preview_image_url, let url = URL(string: link) else { return nil }
            return PostMedia(url: url, isVideo: media.type != "photo", width: media.width, height: media.height)
        }
    }
}

struct XClient {
    let accessToken: String

    struct Failure: LocalizedError {
        let status: Int
        let message: String
        var errorDescription: String? { "X error (\(status)): \(message)" }
    }

    func me() async throws -> XUser {
        struct Response: Decodable { let data: XUser }
        let response: Response = try await send("GET", "users/me?user.fields=profile_image_url")
        return response.data
    }

    /// Fields asked for on every call that returns posts: thread ID, parent post, numbers,
    /// and the authors of both the posts and their parents, with pictures.
    private static let postFields = "tweet.fields=created_at,conversation_id,referenced_tweets,public_metrics,author_id,attachments,entities"
        + "&expansions=author_id,referenced_tweets.id,referenced_tweets.id.author_id,attachments.media_keys"
        + "&user.fields=profile_image_url"
        + "&media.fields=url,preview_image_url,type,width,height"

    /// Posts that mention the user. The first sync gets the latest 20; later ones only what's newer.
    func mentions(of userID: String, since sinceID: String?) async throws -> XTimeline {
        try await send("GET", "users/\(userID)/mentions?\(Self.pageQuery(since: sinceID))&\(Self.postFields)")
    }

    /// The user's own posts and replies, without reposts.
    func posts(by userID: String, since sinceID: String?) async throws -> XTimeline {
        try await send("GET", "users/\(userID)/tweets?exclude=retweets&\(Self.pageQuery(since: sinceID))&\(Self.postFields)")
    }

    /// Keep the account filter inside the conversation. Parent posts still come via expansions.
    func thread(_ conversationID: String, involving handle: String?, since sinceID: String?) async throws -> XTimeline {
        var query = "conversation_id:\(conversationID)"
        if let handle {
            query += " (from:\(handle) OR to:\(handle) OR @\(handle))"
        }
        var search = URLComponents()
        search.path = "tweets/search/recent"
        search.queryItems = [URLQueryItem(name: "max_results", value: "100"), URLQueryItem(name: "query", value: query)]
        if let sinceID { search.queryItems?.append(URLQueryItem(name: "since_id", value: sinceID)) }
        return try await send("GET", "\(search.string!)&\(Self.postFields)")
    }

    /// Fresh copies of specific posts, for their latest like and reply counts. Up to 100 IDs.
    func lookup(_ ids: [String]) async throws -> XTimeline {
        try await send("GET", "tweets?ids=\(ids.prefix(100).joined(separator: ","))&\(Self.postFields)")
    }

    private static func pageQuery(since sinceID: String?) -> String {
        if let sinceID { return "max_results=100&since_id=\(sinceID)" }
        return "max_results=20"
    }

    /// Publishes a post and returns its ID. Pass replyTo to post it as a reply.
    /// Posts text, optionally as a reply and with images uploaded by uploadImage. Returns the new post's ID.
    func createPost(text: String, replyTo: String? = nil, mediaIDs: [String] = []) async throws -> String {
        struct Body: Encodable {
            struct Reply: Encodable { let in_reply_to_tweet_id: String }
            struct Media: Encodable { let media_ids: [String] }
            let text: String?
            let reply: Reply?
            let media: Media?
        }
        struct Response: Decodable {
            struct Created: Decodable { let id: String }
            let data: Created
        }
        let body = Body(
            text: text.isEmpty ? nil : text,
            reply: replyTo.map { Body.Reply(in_reply_to_tweet_id: $0) },
            media: mediaIDs.isEmpty ? nil : Body.Media(media_ids: mediaIDs)
        )
        let response: Response = try await send("POST", "tweets", body: body)
        return response.data.id
    }

    /// Deletes one of the account's own posts on X.
    func deletePost(_ id: String) async throws {
        struct Response: Decodable {
            struct Result: Decodable { let deleted: Bool }
            let data: Result
        }
        let response: Response = try await send("DELETE", "tweets/\(id)")
        guard response.data.deleted else { throw Failure(status: 200, message: "X said the post wasn't deleted.") }
    }

    /// Uploads one image (JPG, PNG, GIF or WEBP, up to 5 MB) and returns the ID to attach to a post.
    /// Needs the "media" permission: accounts signed in before MiniX asked for it must sign in again.
    func uploadImage(_ data: Data) async throws -> String {
        struct Body: Encodable {
            let media: String
            let media_category = "tweet_image"
        }
        struct Response: Decodable {
            struct Uploaded: Decodable { let id: String }
            let data: Uploaded
        }
        do {
            let response: Response = try await send("POST", "media/upload", body: Body(media: data.base64EncodedString()))
            return response.data.id
        } catch let failure as Failure where failure.status == 401 || failure.status == 403 {
            throw Failure(status: failure.status, message: "X didn't let MiniX upload images for this account. Sign in to it again with Add Account (this asks X for image permission), then send again.")
        }
    }

    private static func ms(since date: Date) -> String {
        "\(Int(Date.now.timeIntervalSince(date) * 1000)) ms"
    }

    private func send<T: Decodable>(_ method: String, _ path: String, body: (some Encodable)? = String?.none) async throws -> T {
        var request = URLRequest(url: URL(string: path, relativeTo: XConfig.apiBaseURL)!)
        request.httpMethod = method
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }

        let started = Date.now
        let name = "\(method) \(path.split(separator: "?").first ?? "")"
        let data: Data, response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch where Task.isCancelled {
            Log.info("x", "\(name) cancelled after \(Self.ms(since: started))")
            throw error
        } catch {
            Log.error("x", "\(name) failed after \(Self.ms(since: started)): \(error.localizedDescription)")
            throw error
        }
        let http = response as? HTTPURLResponse
        let status = http?.statusCode ?? 0
        // How many calls of this kind X still allows in the current 15-minute window.
        let remaining = http?.value(forHTTPHeaderField: "x-rate-limit-remaining").map { " limit-left=\($0)" } ?? ""
        guard (200..<300).contains(status) else {
            let message = Self.errorMessage(from: data)
            Log.error("x", "\(name) → \(status) in \(Self.ms(since: started))\(remaining): \(message)")
            throw Failure(status: status, message: message)
        }
        Log.info("x", "\(name) → \(status) in \(Self.ms(since: started)), \(data.count) bytes\(remaining)")
        do {
            return try Self.decoder.decode(T.self, from: data)
        } catch {
            Log.error("x", "\(name): couldn't read X's answer: \(error)")
            throw error
        }
    }

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        let withFraction = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        decoder.dateDecodingStrategy = .custom { decoder in
            let string = try decoder.singleValueContainer().decode(String.self)
            if let date = try? withFraction.parse(string) { return date }
            if let date = try? Date.ISO8601FormatStyle().parse(string) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad date: \(string)"))
        }
        return decoder
    }()

    /// X errors come as {"detail": …} or {"errors": [{"message": …}]}; fall back to the raw body.
    private static func errorMessage(from data: Data) -> String {
        struct Body: Decodable {
            struct Item: Decodable { let message: String? }
            let detail: String?
            let title: String?
            let errors: [Item]?
        }
        let body = try? JSONDecoder().decode(Body.self, from: data)
        return body?.detail ?? body?.errors?.first?.message ?? body?.title ?? String(decoding: data, as: UTF8.self)
    }
}
