import Foundation

/*
 * Fixed settings for talking to X: the app's Client ID, the sign-in callback,
 * the permissions we ask for, and the API addresses.
 * The Client ID is not a secret: MiniX is a "Native App" (public client) on X,
 * so sign-in uses PKCE instead of a client secret.
 */

enum XConfig {
    static let clientID = "WFVZbmpSOXdLQldHWGNXU0tDSkk6MTpjaQ"
    static let callbackScheme = "minix"
    static let redirectURI = "minix://callback"

    /// Read and write posts, read profiles, and stay signed in (offline.access gives a refresh token).
    static let scopes = ["tweet.read", "tweet.write", "users.read", "media", "offline.access"]

    static let authorizeURL = URL(string: "https://x.com/i/oauth2/authorize")!
    static let tokenURL = URL(string: "https://api.x.com/2/oauth2/token")!
    static let apiBaseURL = URL(string: "https://api.x.com/2/")!
}
