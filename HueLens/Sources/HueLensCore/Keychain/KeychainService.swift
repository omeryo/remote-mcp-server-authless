import Foundation
import Security

actor KeychainService {
    static let shared = KeychainService()
    private init() {}

    // MARK: - Bridge credentials

    func saveBridgeCredential(_ credential: BridgeCredential) throws {
        let data = try JSONEncoder().encode(credential)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.huelens.bridge",
            kSecAttrAccount as String: credential.bridgeId,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        SecItemDelete(query as CFDictionary)
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw HueLensError.keychainError(status) }
    }

    func loadBridgeCredential(bridgeId: String) throws -> BridgeCredential {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.huelens.bridge",
            kSecAttrAccount as String: bridgeId,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            throw HueLensError.credentialsExpired(bridgeId: bridgeId)
        }
        return try JSONDecoder().decode(BridgeCredential.self, from: data)
    }

    func deleteBridgeCredential(bridgeId: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.huelens.bridge",
            kSecAttrAccount as String: bridgeId,
        ]
        SecItemDelete(query as CFDictionary)
    }

    // MARK: - Relay token

    func saveRelayToken(_ token: RelayToken) throws {
        let data = try JSONEncoder().encode(token)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.huelens.relay",
            kSecAttrAccount as String: "relay-token",
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        SecItemDelete(query as CFDictionary)
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw HueLensError.keychainError(status) }
    }

    func loadRelayToken() throws -> RelayToken {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.huelens.relay",
            kSecAttrAccount as String: "relay-token",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            throw HueLensError.authorizationDenied
        }
        return try JSONDecoder().decode(RelayToken.self, from: data)
    }

    func deleteRelayToken() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.huelens.relay",
            kSecAttrAccount as String: "relay-token",
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - Credential types

struct BridgeCredential: Codable, Sendable {
    let bridgeId: String
    let applicationKey: String
    let clientKey: String?
    let certificatePublicKeyHash: String
}

struct RelayToken: Codable, Sendable {
    let userId: String
    let accessToken: String
    let refreshToken: String
    let expiresAt: Date
}
