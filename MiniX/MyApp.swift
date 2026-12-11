import SwiftData
import SwiftUI

@main struct MyApp: App {
    init() {
        Log.start()
    }

    var body: some Scene {
        WindowGroup {
            MainView()
                .frame(minWidth: 900, minHeight: 560)
        }
        .defaultSize(width: 1200, height: 760)
        .modelContainer(for: [StoredPost.self, StoredUser.self, StoredThread.self, AccountState.self])
    }
}
