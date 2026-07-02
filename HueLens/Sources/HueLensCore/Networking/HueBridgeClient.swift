import Foundation
import CryptoKit

// MARK: - Bridge client

public actor HueBridgeClient {
    private let bridgeIP: String
    private let credential: BridgeCredential
    private let session: URLSession
    private var debounceMap: [String: Task<Void, Never>] = [:]

    public init(bridgeIP: String, credential: BridgeCredential) {
        self.bridgeIP = bridgeIP
        self.credential = credential
        let delegate = BridgeTLSDelegate(expectedKeyHash: credential.certificatePublicKeyHash)
        self.session = URLSession(
            configuration: .default,
            delegate: delegate,
            delegateQueue: nil
        )
    }

    // MARK: - Public API

    public func get<T: Decodable>(_ path: String) async throws -> T {
        let request = try makeRequest(method: "GET", path: path)
        let (data, response) = try await session.data(for: request)
        try validateResponse(response)
        return try decode(T.self, from: data)
    }

    public func put<T: Decodable>(_ path: String, body: some Encodable) async throws -> T {
        var request = try makeRequest(method: "PUT", path: path)
        request.httpBody = try JSONEncoder().encode(body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let (data, response) = try await session.data(for: request)
        try validateResponse(response)
        return try decode(T.self, from: data)
    }

    public func post<T: Decodable>(_ path: String, body: some Encodable) async throws -> T {
        var request = try makeRequest(method: "POST", path: path)
        request.httpBody = try JSONEncoder().encode(body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let (data, response) = try await session.data(for: request)
        try validateResponse(response)
        return try decode(T.self, from: data)
    }

    // Fetches the complete resource graph as raw JSON for cache ingestion.
    public func getRawResourceGraph() async throws -> Data {
        let request = try makeRequest(method: "GET", path: "/resource")
        let (data, response) = try await session.data(for: request)
        try validateResponse(response)
        return data
    }

    public func delete(_ path: String) async throws {
        let request = try makeRequest(method: "DELETE", path: path)
        let (data, response) = try await session.data(for: request)
        try validateResponse(response)
        let envelope = try JSONDecoder().decode(HueAPIResponse<HueDeleteResponse>.self, from: data)
        if let error = envelope.errors.first {
            throw HueLensError.apiError(HueBridgeAPIError(description: error.description, type: nil, address: nil))
        }
    }

    // Debounced PUT — coalesces rapid slider updates
    public func debouncedPut(_ path: String, body: some Encodable & Sendable, delay: Duration = .milliseconds(100)) {
        debounceMap[path]?.cancel()
        let encodedBody = body
        debounceMap[path] = Task {
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            _ = try? await put(path, body: encodedBody) as HueAPIResponse<HueEmptyData>
        }
    }

    // MARK: - Event stream

    public nonisolated func eventStream(lastEventId: String? = nil) -> AsyncThrowingStream<HueBridgeEvent, Error> {
        AsyncThrowingStream { continuation in
            Task {
                var storedEventId = lastEventId
                var backoffSeconds: UInt64 = 2

                while !Task.isCancelled {
                    do {
                        var request = URLRequest(url: URL(string: "https://\(bridgeIP)/eventstream/clip/v2")!)
                        request.setValue(credential.applicationKey, forHTTPHeaderField: "hue-application-key")
                        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
                        request.timeoutInterval = 70
                        if let lastId = storedEventId {
                            request.setValue(lastId, forHTTPHeaderField: "Last-Event-ID")
                        }

                        let (asyncBytes, _) = try await session.bytes(for: request)
                        var buffer = ""
                        backoffSeconds = 2

                        for try await byte in asyncBytes {
                            guard !Task.isCancelled else { break }
                            buffer.append(Character(Unicode.Scalar(byte)))
                            if buffer.hasSuffix("\n\n") {
                                if let event = SSEParser.parse(buffer) {
                                    if let id = event.id { storedEventId = id }
                                    for bridgeEvent in event.toBridgeEvents() {
                                        continuation.yield(bridgeEvent)
                                    }
                                }
                                buffer = ""
                            }
                        }
                    } catch {
                        if Task.isCancelled { break }
                        guard backoffSeconds <= 60 else { break }
                        try? await Task.sleep(nanoseconds: backoffSeconds * 1_000_000_000)
                        backoffSeconds = min(backoffSeconds * 2, 60)
                    }
                }
                continuation.finish()
            }
        }
    }

    // MARK: - Private helpers

    private func makeRequest(method: String, path: String) throws -> URLRequest {
        guard let url = URL(string: "https://\(bridgeIP)/clip/v2\(path)") else {
            throw HueLensError.invalidBridgeResponse
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(credential.applicationKey, forHTTPHeaderField: "hue-application-key")
        request.timeoutInterval = 10
        return request
    }

    private func validateResponse(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { throw HueLensError.invalidBridgeResponse }
        switch http.statusCode {
        case 200...299: break
        case 401, 403: throw HueLensError.authorizationDenied
        case 404: throw HueLensError.resourceNotFound(id: http.url?.lastPathComponent ?? "unknown")
        default: throw HueLensError.invalidBridgeResponse
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder.hue.decode(type, from: data)
        } catch {
            throw HueLensError.decodeFailure(underlying: error)
        }
    }
}

// MARK: - TLS delegate (certificate pinning)

private final class BridgeTLSDelegate: NSObject, URLSessionDelegate, Sendable {
    let expectedKeyHash: String

    init(expectedKeyHash: String) {
        self.expectedKeyHash = expectedKeyHash
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let serverTrust = challenge.protectionSpace.serverTrust else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }

        guard let chain = SecTrustCopyCertificateChain(serverTrust) as? [SecCertificate],
              let leaf = chain.first else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }

        guard let publicKey = SecCertificateCopyKey(leaf),
              let keyData = SecKeyCopyExternalRepresentation(publicKey, nil) as Data? else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }

        let hash = SHA256.hash(data: keyData).compactMap { String(format: "%02x", $0) }.joined()

        if hash == expectedKeyHash {
            completionHandler(.useCredential, URLCredential(trust: serverTrust))
        } else {
            completionHandler(.cancelAuthenticationChallenge, nil)
        }
    }
}

// MARK: - First-connection TLS handler (accepts any cert, returns its hash)

final class FirstConnectionTLSDelegate: NSObject, URLSessionDelegate, @unchecked Sendable {
    private(set) var capturedKeyHash: String?

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let serverTrust = challenge.protectionSpace.serverTrust else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }

        if let chain = SecTrustCopyCertificateChain(serverTrust) as? [SecCertificate],
           let leaf = chain.first,
           let publicKey = SecCertificateCopyKey(leaf),
           let keyData = SecKeyCopyExternalRepresentation(publicKey, nil) as Data? {
            capturedKeyHash = SHA256.hash(data: keyData).compactMap { String(format: "%02x", $0) }.joined()
        }

        completionHandler(.useCredential, URLCredential(trust: serverTrust))
    }
}

// MARK: - SSE parser

private enum SSEParser {
    struct SSEEvent {
        var id: String?
        var event: String?
        var data: String?

        func toBridgeEvents() -> [HueBridgeEvent] {
            guard let data, !data.isEmpty,
                  let jsonData = data.data(using: .utf8),
                  let events = try? JSONDecoder.hue.decode([HueBridgeEventPayload].self, from: jsonData)
            else { return [] }
            return events.flatMap { $0.toBridgeEvents() }
        }
    }

    static func parse(_ raw: String) -> SSEEvent? {
        var event = SSEEvent()
        var hasContent = false
        for line in raw.components(separatedBy: "\n") {
            if line.hasPrefix("id:") {
                event.id = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("event:") {
                event.event = String(line.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                hasContent = true
            } else if line.hasPrefix("data:") {
                let data = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                event.data = (event.data.map { $0 + "\n" } ?? "") + data
                hasContent = true
            }
        }
        return hasContent ? event : nil
    }
}

// MARK: - Bridge event types

public enum HueBridgeEvent: Sendable {
    case add(resourceType: HueResourceType, id: UUID, data: Data)
    case update(resourceType: HueResourceType, id: UUID, data: Data)
    case delete(resourceType: HueResourceType, id: UUID)
    case error(message: String)
}

private struct HueBridgeEventPayload: Decodable {
    let type: String
    let data: [HueBridgeEventData]

    func toBridgeEvents() -> [HueBridgeEvent] {
        data.compactMap { item in
            guard let id = item.id else { return nil }
            switch type {
            case "add":
                return .add(resourceType: item.type, id: id, data: item.rawData ?? Data())
            case "update":
                return .update(resourceType: item.type, id: id, data: item.rawData ?? Data())
            case "delete":
                return .delete(resourceType: item.type, id: id)
            case "error":
                return .error(message: item.type)
            default:
                return nil
            }
        }
    }
}

private struct HueBridgeEventData: Decodable {
    let id: UUID?
    let type: HueResourceType
    let rawData: Data?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id)
        type = (try? container.decode(HueResourceType.self, forKey: .type)) ?? .unknown
        rawData = try? JSONEncoder().encode(container.decodeIfPresent(Data.self, forKey: .id))
        // Capture full object as raw data for cache storage
    }

    enum CodingKeys: String, CodingKey {
        case id, type
    }
}

// MARK: - Helpers

private struct HueDeleteResponse: Decodable {
    let rid: UUID?
    let rtype: String?
}

struct HueEmptyData: Decodable {}

extension JSONDecoder {
    static let hue: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .useDefaultKeys
        return d
    }()
}
