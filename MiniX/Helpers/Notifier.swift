import Foundation
import UserNotifications

/*
 * Shows a system notification when a refresh finds new mentions or replies.
 * Refresh only runs while the app is open (launch, ⌘R, after sign-in), so these
 * only appear then. The first sync of an account never notifies: that's old news.
 * More than 3 at once become one summary, so a long break doesn't flood the screen.
 */

enum Notifier {
    private static let maxSeparate = 3

    /// Asks once for permission. macOS remembers the answer, so later calls return right away.
    static func requestPermission() {
        Task {
            do {
                let isAllowed = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
                Log.info("notify", "Notifications \(isAllowed ? "allowed" : "not allowed")")
            } catch let error as UNError where error.code == .notificationsNotAllowed {
                Log.info("notify", "Notifications are turned off for MiniX in System Settings")
            } catch {
                Log.error("notify", "Couldn't ask for notification permission: \(error.localizedDescription)")
            }
        }
    }

    /// One notification per new post, or one summary when there are many.
    static func notify(newPosts posts: [XPost], users: [XUser], accountHandle: String) {
        guard !posts.isEmpty else { return }
        let names = Dictionary(users.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        if posts.count > maxSeparate {
            let people = Set(posts.compactMap { names[$0.author_id]?.name }).sorted()
            send(
                id: "summary-\(posts[0].id)",
                title: "\(posts.count) new mentions for @\(accountHandle)",
                body: "From " + ListFormatter.localizedString(byJoining: Array(people.prefix(4))) + (people.count > 4 ? " and others" : "")
            )
        } else {
            for post in posts {
                let author = names[post.author_id]
                send(
                    id: post.id,
                    title: author.map { "\($0.name) (@\($0.username))" } ?? "New mention",
                    subtitle: post.replyToID == nil ? "Mentioned @\(accountHandle)" : "Replied to @\(accountHandle)",
                    body: post.text
                )
            }
        }
        Log.info("notify", "Notified about \(posts.count) new post(s) for @\(accountHandle)")
    }

    private static func send(id: String, title: String, subtitle: String = "", body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.subtitle = subtitle
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil)) { error in
            if let error { Log.error("notify", "Couldn't show a notification: \(error.localizedDescription)") }
        }
    }
}
