import Foundation
import Security

/*
 * Small wrapper around the Keychain for storing secrets as Data.
 * Used by AccountStore to keep each X account's login tokens. Items are generic
 * passwords under one service name, keyed by account ID. On the Mac this uses the
 * classic login keychain: the modern one fails with -34018 (missing entitlement)
 * unless the app has a keychain-access-groups entitlement and provisioning profile.
 */

enum Keychain {
    static let service = "MiniX.accounts"

    private static func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]
    }

    static func save(_ data: Data, for key: String) throws {
        var query = baseQuery()
        query[kSecAttrAccount as String] = key
        let status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            query[kSecValueData as String] = data
            try check(SecItemAdd(query as CFDictionary, nil))
        } else {
            try check(status)
        }
    }

    static func delete(_ key: String) throws {
        var query = baseQuery()
        query[kSecAttrAccount as String] = key
        let status = SecItemDelete(query as CFDictionary)
        if status != errSecItemNotFound { try check(status) }
    }

    static func load(_ key: String) throws -> Data? {
        var query = baseQuery()
        query[kSecAttrAccount as String] = key
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        try check(status)
        return result as? Data
    }

    /// Every stored item, keyed by account ID.
    /// Lists the keys first, then loads each one: the classic Mac keychain returns -50
    /// when asked for the data of all items in one call.
    static func all() throws -> [String: Data] {
        var query = baseQuery()
        query[kSecMatchLimit as String] = kSecMatchLimitAll
        query[kSecReturnAttributes as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return [:] }
        try check(status)
        var items: [String: Data] = [:]
        for item in result as? [[String: Any]] ?? [] {
            if let key = item[kSecAttrAccount as String] as? String, let data = try load(key) {
                items[key] = data
            }
        }
        return items
    }

    struct Failure: LocalizedError {
        let status: OSStatus
        var errorDescription: String? {
            "Keychain error \(status): \(SecCopyErrorMessageString(status, nil) as String? ?? "unknown")"
        }
    }

    private static func check(_ status: OSStatus) throws {
        if status != errSecSuccess { throw Failure(status: status) }
    }
}
