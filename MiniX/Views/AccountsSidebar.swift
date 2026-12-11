import SwiftUI

/*
 * Left column: the list of signed-in X accounts.
 * Each row shows the account's avatar, name and handle, with a badge for unread
 * conversations. Right-click an account to sign out. "Add Account" starts the X sign-in.
 */

struct AccountsSidebar: View {
    let accounts: [Account]
    let unreadCounts: [String: Int]
    @Binding var selection: String?
    let onAddAccount: () -> Void
    let onSignOut: (Account) -> Void

    var body: some View {
        List(selection: $selection) {
            Section("Accounts") {
                ForEach(accounts) { account in
                    HStack(spacing: 10) {
                        Avatar(name: account.name, handle: account.handle, imageURL: account.avatarURL, size: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(account.name)
                            Text("@\(account.handle)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                    .badge(unreadCounts[account.id] ?? 0)
                    .tag(account.id)
                    .contextMenu {
                        Button("Sign Out of @\(account.handle)", role: .destructive) { onSignOut(account) }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: onAddAccount) {
                Label("Add Account", systemImage: "plus")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.borderless)
            .padding(12)
        }
    }
}

#Preview {
    AccountsSidebar(
        accounts: [Account(id: "a", name: "Vojto", handle: "vojto"), Account(id: "b", name: "MiniX", handle: "minixapp")],
        unreadCounts: ["a": 2],
        selection: .constant("a"),
        onAddAccount: {},
        onSignOut: { _ in }
    )
    .frame(width: 240, height: 400)
}
