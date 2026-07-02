import Foundation

public actor CommandExecutor {
    private let client: HueBridgeClient
    private var pendingReenable: [String: Task<Void, Never>] = [:]

    public init(client: HueBridgeClient) {
        self.client = client
    }

    // Executes a batch of operations, serializing writes to the same resource.
    public func execute(_ command: HueLensCommand) async throws -> [OperationResult] {
        var results: [OperationResult] = []

        for operation in command.operations {
            do {
                try await execute(operation)
                results.append(OperationResult(operation: operation, success: true, error: nil))
            } catch {
                results.append(OperationResult(operation: operation, success: false, error: error))
            }
        }

        return results
    }

    // MARK: - Individual operation execution

    private func execute(_ operation: HueBridgeOperation) async throws {
        switch operation {
        case .setOn(let id, let type_, let on):
            let path = clipV2Path(resourceType: type_, id: id)
            let body = ["on": ["on": on]]
            let _: HueAPIResponse<HueEmptyData> = try await client.put(path, body: body)

        case .setBrightness(let id, let brightness):
            let path = "/resource/light/\(id)"
            let body = ["dimming": ["brightness": brightness]]
            let _: HueAPIResponse<HueEmptyData> = try await client.put(path, body: body)

        case .setColorTemperature(let id, let mirek):
            let path = "/resource/light/\(id)"
            let body = ["color_temperature": ["mirek": mirek]]
            let _: HueAPIResponse<HueEmptyData> = try await client.put(path, body: body)

        case .setColor(let id, let x, let y):
            let path = "/resource/light/\(id)"
            let body = ["color": ["xy": ["x": x, "y": y]]]
            let _: HueAPIResponse<HueEmptyData> = try await client.put(path, body: body)

        case .recallScene(let id):
            let path = "/resource/scene/\(id)"
            let body = ["recall": ["action": "active"]]
            let _: HueAPIResponse<HueEmptyData> = try await client.put(path, body: body)

        case .setSensorEnabled(let id, let type_, let enabled):
            let path = clipV2Path(resourceType: type_, id: id)
            let body = ["enabled": enabled]
            let _: HueAPIResponse<HueEmptyData> = try await client.put(path, body: body)

        case .scheduleSensorReenable(let id, let type_, let after):
            pendingReenable[id]?.cancel()
            let localClient = client
            pendingReenable[id] = Task {
                try? await Task.sleep(for: after)
                guard !Task.isCancelled else { return }
                let path = clipV2Path(resourceType: type_, id: id)
                let body = ["enabled": true]
                let _: HueAPIResponse<HueEmptyData>? = try? await localClient.put(path, body: body)
            }
        }
    }

    private func clipV2Path(resourceType: HueResourceType, id: String) -> String {
        switch resourceType {
        case .light: "/resource/light/\(id)"
        case .groupedLight: "/resource/grouped_light/\(id)"
        case .motion: "/resource/motion/\(id)"
        case .temperature: "/resource/temperature/\(id)"
        case .lightLevel: "/resource/light_level/\(id)"
        case .contact: "/resource/contact/\(id)"
        case .scene: "/resource/scene/\(id)"
        case .room: "/resource/room/\(id)"
        case .zone: "/resource/zone/\(id)"
        default: "/resource/\(resourceType.rawValue)/\(id)"
        }
    }
}

public struct OperationResult: Sendable {
    public let operation: HueBridgeOperation
    public let success: Bool
    public let error: Error?
}
