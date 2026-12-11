import Foundation

/*
 * Date helpers for showing post times the way X does.
 * Used by conversation rows and posts: "now", "12m", "3h", "2d", then a short date.
 */

extension Date {
    var shortAgo: String {
        let seconds = Date.now.timeIntervalSince(self)
        switch seconds {
        case ..<60: return "now"
        case ..<3600: return "\(Int(seconds / 60))m"
        case ..<86400: return "\(Int(seconds / 3600))h"
        case ..<(7 * 86400): return "\(Int(seconds / 86400))d"
        default: return formatted(.dateTime.month(.abbreviated).day())
        }
    }
}
