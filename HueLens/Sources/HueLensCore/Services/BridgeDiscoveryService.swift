import Foundation
import Network

// MARK: - Discovered bridge

struct DiscoveredBridge: Identifiable, Sendable, Hashable {
    let id: String
    let ip: String
    let port: Int
    let source: DiscoverySource

    enum DiscoverySource: Sendable, Hashable {
        case mdns, nupnp, manual
    }
}

// MARK: - Discovery service

actor BridgeDiscoveryService {
    private var mdnsBrowser: NWBrowser?
    private var continuation: AsyncStream<[DiscoveredBridge]>.Continuation?
    private var discovered: [String: DiscoveredBridge] = [:]

    func discover() -> AsyncStream<[DiscoveredBridge]> {
        AsyncStream { continuation in
            self.continuation = continuation
            Task {
                await self.startMDNS()
                await self.fetchNUPnP()
            }
        }
    }

    func probe(ip: String) async throws -> DiscoveredBridge {
        let delegate = FirstConnectionTLSDelegate()
        let session = URLSession(configuration: .ephemeral, delegate: delegate, delegateQueue: nil)
        defer { session.invalidateAndCancel() }

        guard let url = URL(string: "https://\(ip)/clip/v2/resource/bridge") else {
            throw HueLensError.bridgeNotFound
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 5

        let (data, _) = try await session.data(for: request)
        let response = try JSONDecoder.hue.decode(HueAPIResponse<HueBridgeResource>.self, from: data)
        guard let bridge = response.data.first, let bridgeId = bridge.bridgeId else {
            throw HueLensError.bridgeNotFound
        }

        return DiscoveredBridge(id: bridgeId, ip: ip, port: 443, source: .manual)
    }

    func stop() {
        mdnsBrowser?.cancel()
        mdnsBrowser = nil
        continuation?.finish()
        continuation = nil
    }

    // MARK: - Private

    private func startMDNS() {
        let params = NWParameters()
        params.includePeerToPeer = false
        let browser = NWBrowser(for: .bonjour(type: "_hue._tcp.", domain: "local."), using: params)

        browser.browseResultsChangedHandler = { [weak self] results, _ in
            Task { await self?.handleMDNSResults(results) }
        }
        browser.stateUpdateHandler = { _ in }
        browser.start(queue: .global(qos: .userInitiated))
        self.mdnsBrowser = browser
    }

    private func handleMDNSResults(_ results: Set<NWBrowser.Result>) {
        for result in results {
            if case .service(let name, _, _, _) = result.endpoint {
                let params = NWParameters.tcp
                let connection = NWConnection(to: result.endpoint, using: params)
                connection.stateUpdateHandler = { [weak self] state in
                    if case .ready = state {
                        if let innerEndpoint = connection.currentPath?.remoteEndpoint,
                           case .hostPort(let host, let port) = innerEndpoint {
                            let ip = "\(host)"
                            let bridgeId = name.components(separatedBy: "-").last ?? name
                            let bridge = DiscoveredBridge(id: bridgeId, ip: ip, port: Int(port.rawValue), source: .mdns)
                            Task { await self?.addBridge(bridge) }
                        }
                        connection.cancel()
                    }
                }
                connection.start(queue: .global(qos: .background))
            }
        }
    }

    private func fetchNUPnP() async {
        guard let url = URL(string: "https://discovery.meethue.com/") else { return }
        guard let (data, _) = try? await URLSession.shared.data(from: url) else { return }

        struct NUPnPEntry: Decodable {
            let id: String
            let internalipaddress: String
            let port: Int?
        }

        guard let entries = try? JSONDecoder().decode([NUPnPEntry].self, from: data) else { return }
        for entry in entries {
            let bridge = DiscoveredBridge(
                id: entry.id,
                ip: entry.internalipaddress,
                port: entry.port ?? 443,
                source: .nupnp
            )
            addBridge(bridge)
        }
    }

    private func addBridge(_ bridge: DiscoveredBridge) {
        discovered[bridge.id] = bridge
        continuation?.yield(Array(discovered.values))
    }
}
