import Foundation
import Security

public actor KeychainService {
    public static let shared = KeychainService()
    private init() {}

    // MARK: - Bridge credentials

    public func saveBridgeCredential(_ credential: BridgeCredential) throws {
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

    public func loadBridgeCredential(bridgeId: String) throws -> BridgeCredential {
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

    public func deleteBridgeCredential(bridgeId: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.huelens.bridge",
            kSecAttrAccount as String: bridgeId,
        ]
        SecItemDelete(query as CFDictionary)
    }

    // MARK: - Relay token

    public func saveRelayToken(_ token: RelayToken) throws {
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

    public func loadRelayToken() throws -> RelayToken {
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

    public func deleteRelayToken() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.huelens.relay",
            kSecAttrAccount as String: "relay-token",
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - Credential types

public struct BridgeCredential: Codable, Sendable {
    public let bridgeId: String
    public let applicationKey: String
    public let clientKey: String?
    public let certificatePublicKeyHash: String

    public init(bridgeId: String, applicationKey: String, clientKey: String?, certificatePublicKeyHash: String) {
        self.bridgeId = bridgeId
        self.applicationKey = applicationKey
        self.clientKey = clientKey
        self.certificatePublicKeyHash = certificatePublicKeyHash
    }
}

public struct RelayToken: Codable, Sendable {
    public let userId: String
    public let accessToken: String
    public let refreshToken: String
    public let expiresAt: Date

    public init(userId: String, accessToken: String, refreshToken: String, expiresAt: Date) {
        self.userId = userId
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
    }
}
