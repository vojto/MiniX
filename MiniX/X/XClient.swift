import Foundation

/*
 * Calls the X API for one signed-in account.
 * Get one from AccountStore.client(for:), which makes sure the token is fresh.
 * Each method is one API call; errors carry X's own message so they can be shown as-is.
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

    /// Publishes a post and returns its ID. Pass replyTo to post it as a reply.
    func createPost(text: String, replyTo: String? = nil) async throws -> String {
        struct Body: Encodable {
            struct Reply: Encodable { let in_reply_to_tweet_id: String }
            let text: String
            let reply: Reply?
        }
        struct Response: Decodable {
            struct Created: Decodable { let id: String }
            let data: Created
        }
        let body = Body(text: text, reply: replyTo.map { Body.Reply(in_reply_to_tweet_id: $0) })
        let response: Response = try await send("POST", "tweets", body: body)
        return response.data.id
    }

    private func send<T: Decodable>(_ method: String, _ path: String, body: (some Encodable)? = String?.none) async throws -> T {
        var request = URLRequest(url: URL(string: path, relativeTo: XConfig.apiBaseURL)!)
        request.httpMethod = method
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw Failure(status: status, message: Self.errorMessage(from: data))
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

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
