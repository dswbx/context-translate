import Foundation
import Security

struct KeychainError: LocalizedError, Equatable {
    let status: OSStatus

    var message: String {
        let detail = SecCopyErrorMessageString(status, nil) as String? ?? "Unknown error"
        return "\(detail) (OSStatus \(status))"
    }

    var errorDescription: String? {
        message
    }
}

/// Generic-password Keychain access.
enum KeychainPasswordStore {
    /// Returns nil when the item does not exist. Throws for other failures, for example a denied access prompt.
    static func readData(service: String, account: String) throws -> Data? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess else {
            throw KeychainError(status: status)
        }
        return result as? Data
    }

    static func save(_ data: Data, service: String, account: String) throws {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]
        let attributes: [CFString: Any] = [
            kSecValueData: data,
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }

        guard updateStatus == errSecItemNotFound else {
            throw KeychainError(status: updateStatus)
        }

        var addQuery = query
        addQuery[kSecValueData] = data
        addQuery[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw KeychainError(status: addStatus)
        }
    }

    static func delete(service: String, account: String) throws {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError(status: status)
        }
    }
}

/// JSON form of the provider-to-key dictionary stored in one Keychain item.
enum APIKeyDictionary {
    static func encode(_ keys: [AIProvider: String]) throws -> Data {
        let raw = Dictionary(uniqueKeysWithValues: keys.map { ($0.key.rawValue, $0.value) })
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(raw)
    }

    /// Ignores unknown providers and empty keys. Returns an empty dictionary for unreadable data.
    static func decode(_ data: Data) -> [AIProvider: String] {
        guard let raw = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        var keys: [AIProvider: String] = [:]
        for (name, key) in raw {
            guard let provider = AIProvider(rawValue: name), !key.isEmpty else {
                continue
            }
            keys[provider] = key
        }
        return keys
    }
}

/// Stores all provider API keys in one Keychain item and reads it at most once per app run.
/// One item means one Keychain prompt after an ad-hoc signed update, not one per provider.
@MainActor
final class APIKeyStore {
    static let service = "ContextTranslateDiscovery.APIKeys"
    static let account = "keys"
    static let legacyOpenRouterService = "ContextTranslateDiscovery.OpenRouter"
    static let legacyOpenRouterAccount = "apiKey"

    private var cache: [AIProvider: String]?

    /// Reads Keychain on first call only. A failed read is not cached, so a later call can retry.
    func keys() throws -> [AIProvider: String] {
        if let cache {
            return cache
        }

        var keys: [AIProvider: String] = [:]
        if let data = try KeychainPasswordStore.readData(service: Self.service, account: Self.account) {
            keys = APIKeyDictionary.decode(data)
        }
        keys = migrateLegacyOpenRouterKey(into: keys)
        cache = keys
        return keys
    }

    func key(for provider: AIProvider) throws -> String? {
        try keys()[provider]
    }

    func setKey(_ key: String, for provider: AIProvider) throws {
        var keys = try keys()
        keys[provider] = key
        try write(keys)
    }

    func removeKey(for provider: AIProvider) throws {
        var keys = try keys()
        keys[provider] = nil
        try write(keys)
        if provider == .openRouter {
            // Stops a failed earlier migration from bringing the key back next run.
            try? KeychainPasswordStore.delete(service: Self.legacyOpenRouterService, account: Self.legacyOpenRouterAccount)
        }
    }

    private func write(_ keys: [AIProvider: String]) throws {
        if keys.isEmpty {
            try KeychainPasswordStore.delete(service: Self.service, account: Self.account)
        } else {
            try KeychainPasswordStore.save(APIKeyDictionary.encode(keys), service: Self.service, account: Self.account)
        }
        cache = keys
    }

    /// Copies the old OpenRouter-only item into the shared item, then deletes the old item.
    private func migrateLegacyOpenRouterKey(into keys: [AIProvider: String]) -> [AIProvider: String] {
        guard keys[.openRouter] == nil,
              let data = try? KeychainPasswordStore.readData(
                service: Self.legacyOpenRouterService,
                account: Self.legacyOpenRouterAccount
              ),
              let legacyKey = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !legacyKey.isEmpty else {
            return keys
        }

        var migrated = keys
        migrated[.openRouter] = legacyKey
        do {
            try KeychainPasswordStore.save(APIKeyDictionary.encode(migrated), service: Self.service, account: Self.account)
            try? KeychainPasswordStore.delete(service: Self.legacyOpenRouterService, account: Self.legacyOpenRouterAccount)
        } catch {
            // Keep the old item. The key still works for this run and migration retries next run.
        }
        return migrated
    }
}
