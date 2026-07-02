import Foundation
import CryptoKit

public actor BridgeAuthService {
    public init() {}

    // Attempts to register with the bridge using the link-button flow.
    // The user must press the physical link button before calling this.
    public func register(bridge: DiscoveredBridge, deviceName: String) async throws -> BridgeCredential {
        let tlsDelegate = FirstConnectionTLSDelegate()
        let session = URLSession(
            configuration: .ephemeral,
            delegate: tlsDelegate,
            delegateQueue: nil
        )
        defer { session.invalidateAndCancel() }

        guard let url = URL(string: "https://\(bridge.ip)/api") else {
            throw HueLensError.invalidBridgeResponse
        }

        let body = RegistrationRequest(
            devicetype: "HueLens#\(deviceName)",
            generateclientkey: true
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 35

        let (data, _) = try await session.data(for: request)

        let responses = try JSONDecoder().decode([RegistrationResponse].self, from: data)
        guard let first = responses.first else { throw HueLensError.invalidBridgeResponse }

        if let error = first.error {
            if error.type == 101 {
                throw HueLensError.linkButtonNotPressed
            }
            throw HueLensError.apiError(HueBridgeAPIError(description: error.description, type: error.type, address: nil))
        }

        guard let success = first.success else { throw HueLensError.invalidBridgeResponse }

        guard let keyHash = tlsDelegate.capturedKeyHash else {
            throw HueLensError.certificateMismatch(bridgeId: bridge.id)
        }

        return BridgeCredential(
            bridgeId: bridge.id,
            applicationKey: success.username,
            clientKey: success.clientkey,
            certificatePublicKeyHash: keyHash
        )
    }

    // Validates existing credentials by making a lightweight API call.
    public func validateCredential(_ credential: BridgeCredential, bridgeIP: String) async throws {
        let client = HueBridgeClient(bridgeIP: bridgeIP, credential: credential)
        let _: HueAPIResponse<HueBridgeResource> = try await client.get("/resource/bridge")
    }
}

// MARK: - Registration DTOs (CLIP v1 — link button uses legacy endpoint)

private struct RegistrationRequest: Encodable {
    let devicetype: String
    let generateclientkey: Bool
}

private struct RegistrationResponse: Decodable {
    let success: RegistrationSuccess?
    let error: RegistrationError?
}

private struct RegistrationSuccess: Decodable {
    let username: String
    let clientkey: String?
}

private struct RegistrationError: Decodable {
    let type: Int
    let address: String?
    let description: String
}
