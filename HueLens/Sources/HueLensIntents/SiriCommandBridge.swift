import Foundation
import SwiftData
import HueLensCore

// Bridges Siri intents to the active HueBridgeClient.
// Uses the same shared ModelContainer as the main app.
actor SiriCommandBridge {
    static let shared = SiriCommandBridge()
    private init() {}

    func disableSensor(id: String, duration: Duration?) async throws {
        let (client, cache) = try await resolveClientAndCache()
        let executor = CommandExecutor(client: client)
        var ops: [HueBridgeOperation] = [
            .setSensorEnabled(sensorId: id, sensorType: sensorType(id: id, cache: cache), enabled: false),
        ]
        if let duration {
            ops.append(.scheduleSensorReenable(sensorId: id, sensorType: sensorType(id: id, cache: cache), after: duration))
        }
        let cmd = HueLensCommand(intent: .disableSensor(duration: duration), targets: [], operations: ops, confidence: 1, confirmationPhrase: "")
        _ = try await executor.execute(cmd)
    }

    func enableSensor(id: String) async throws {
        let (client, cache) = try await resolveClientAndCache()
        let executor = CommandExecutor(client: client)
        let op = HueBridgeOperation.setSensorEnabled(sensorId: id, sensorType: sensorType(id: id, cache: cache), enabled: true)
        let cmd = HueLensCommand(intent: .enableSensor, targets: [], operations: [op], confidence: 1, confirmationPhrase: "")
        _ = try await executor.execute(cmd)
    }

    func controlLight(id: String, action: ControlLightIntent.LightAction, brightness: Double?) async throws {
        let (client, _) = try await resolveClientAndCache()
        let executor = CommandExecutor(client: client)
        var ops: [HueBridgeOperation] = []

        switch action {
        case .on: ops.append(.setOn(resourceId: id, resourceType: .light, on: true))
        case .off: ops.append(.setOn(resourceId: id, resourceType: .light, on: false))
        case .toggle:
            // Read current state to toggle
            ops.append(.setOn(resourceId: id, resourceType: .light, on: true))
        }

        if let brightness {
            ops.append(.setBrightness(resourceId: id, brightness: brightness))
        }

        let cmd = HueLensCommand(intent: .control, targets: [], operations: ops, confidence: 1, confirmationPhrase: "")
        _ = try await executor.execute(cmd)
    }

    func recallScene(id: String) async throws {
        let (client, _) = try await resolveClientAndCache()
        let executor = CommandExecutor(client: client)
        let op = HueBridgeOperation.recallScene(sceneId: id)
        let cmd = HueLensCommand(intent: .recallScene, targets: [], operations: [op], confidence: 1, confirmationPhrase: "")
        _ = try await executor.execute(cmd)
    }

    func runActivity(_ activity: String) async throws -> String {
        let container = try HueLensSchema.makeContainer()
        let ctx = ModelContext(container)
        let (client, _) = try await resolveClientAndCache()
        let engine = IntentEngine(modelContext: ctx)
        let command = await engine.parse(activity)
        let executor = CommandExecutor(client: client)
        _ = try await executor.execute(command)
        return command.confirmationPhrase
    }

    // MARK: - Private

    private func resolveClientAndCache() async throws -> (HueBridgeClient, ModelContext) {
        let container = try HueLensSchema.makeContainer()
        let ctx = ModelContext(container)
        let bridges = try ctx.fetch(FetchDescriptor<StoredBridge>(predicate: #Predicate { $0.isActive }))
        guard let bridge = bridges.first else { throw HueLensError.bridgeNotFound }
        let credential = try await KeychainService.shared.loadBridgeCredential(bridgeId: bridge.bridgeId)
        let client = HueBridgeClient(bridgeIP: bridge.lastKnownIP, credential: credential)
        return (client, ctx)
    }

    private func sensorType(id: String, cache: ModelContext) -> HueResourceType {
        let resources = (try? cache.fetch(FetchDescriptor<CachedHueResource>(predicate: #Predicate { $0.resourceId == id }))) ?? []
        return resources.first?.hueResourceType ?? .motion
    }
}
