import Foundation

public enum HueLensError: Error, Sendable, LocalizedError {
    case bridgeNotFound
    case linkButtonNotPressed
    case credentialsExpired(bridgeId: String)
    case certificateMismatch(bridgeId: String)
    case apiError(HueBridgeAPIError)
    case networkUnavailable
    case resourceNotFound(id: String)
    case decodeFailure(underlying: Error)
    case relayConnectionFailed(reason: String)
    case alexaDirectiveTimeout
    case keychainError(OSStatus)
    case invalidBridgeResponse
    case authorizationDenied
    case multipleErrors([HueLensError])

    public var errorDescription: String? {
        switch self {
        case .bridgeNotFound:
            "No Hue Bridge found on the local network. Make sure the bridge is powered on and connected."
        case .linkButtonNotPressed:
            "The link button on the bridge was not pressed. Press it and try again within 30 seconds."
        case .credentialsExpired(let id):
            "Connection to bridge \(id) expired. Please reconnect."
        case .certificateMismatch(let id):
            "The bridge \(id) is presenting a different certificate than expected. This may indicate a network attack or bridge replacement."
        case .apiError(let e):
            "Bridge API error: \(e.description)"
        case .networkUnavailable:
            "Network is unavailable. Check your Wi-Fi connection."
        case .resourceNotFound(let id):
            "Resource \(id) was not found on the bridge."
        case .decodeFailure:
            "Failed to decode the bridge response. The bridge may be running incompatible firmware."
        case .relayConnectionFailed(let reason):
            "Relay connection failed: \(reason)"
        case .alexaDirectiveTimeout:
            "Alexa did not receive a response in time. Make sure the app is running."
        case .keychainError(let status):
            "Keychain error (code \(status)). Please try again."
        case .invalidBridgeResponse:
            "Received an invalid response from the bridge."
        case .authorizationDenied:
            "Authorization was denied."
        case .multipleErrors(let errors):
            "Multiple errors: \(errors.map(\.localizedDescription).joined(separator: ", "))"
        }
    }

    public var recoverySuggestion: String? {
        switch self {
        case .linkButtonNotPressed:
            "Press the round button on top of the Hue Bridge, then tap Connect within 30 seconds."
        case .certificateMismatch:
            "If you recently replaced your bridge, tap 'Re-pin Certificate' to trust the new bridge. Otherwise, do not proceed."
        case .networkUnavailable:
            "Connect to the same Wi-Fi network as your Hue Bridge."
        case .credentialsExpired:
            "Open HueLens and go through the connection setup again."
        default:
            nil
        }
    }
}

public struct HueBridgeAPIError: Sendable, Codable {
    public let description: String
    public let type: Int?
    public let address: String?

    public init(description: String, type: Int?, address: String?) {
        self.description = description
        self.type = type
        self.address = address
    }
}
