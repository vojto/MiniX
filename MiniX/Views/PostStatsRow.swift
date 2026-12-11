import SwiftUI

/*
 * A post's numbers in one quiet line: replies, reposts, likes and views.
 * Used under posts in a thread, and under your own posts in the conversation list.
 * Zeros are hidden, so a brand-new post shows nothing.
 */

struct PostStatsRow: View {
    let stats: PostStats

    private var items: [(symbol: String, value: Int, label: String)] {
        [
            ("bubble.left", stats.replies, "replies"),
            ("arrow.2.squarepath", stats.reposts, "reposts"),
            ("heart", stats.likes, "likes"),
            ("chart.bar", stats.views, "views")
        ].filter { $0.value > 0 }
    }

    var body: some View {
        if !items.isEmpty {
            HStack(spacing: 14) {
                ForEach(items, id: \.symbol) { item in
                    HStack(spacing: 3) {
                        Image(systemName: item.symbol)
                        Text("\(item.value)")
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(item.value) \(item.label)")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
    }
}

#Preview {
    PostStatsRow(stats: PostStats(likes: 12, reposts: 1, replies: 3, views: 1554))
        .padding()
}
