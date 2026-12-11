#if os(macOS)
import AppKit
#else
import UserNotifications
#endif

/*
 * The number on the app icon: how many threads are unread across all accounts.
 * Mac: the Dock icon. iPhone (later): the home screen icon.
 */

enum AppBadge {
    static func set(_ count: Int) {
        #if os(macOS)
        NSApp.dockTile.badgeLabel = count > 0 ? "\(count)" : nil
        #else
        UNUserNotificationCenter.current().setBadgeCount(count)
        #endif
    }
}
