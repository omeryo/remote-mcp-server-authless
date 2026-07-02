import Foundation

// MARK: - Command value type

public struct HueLensCommand: Sendable {
    public let intent: IntentClass
    public let targets: [CommandTarget]
    public let operations: [HueBridgeOperation]
    public let confidence: Double
    public let confirmationPhrase: String

    public init(
        intent: IntentClass,
        targets: [CommandTarget],
        operations: [HueBridgeOperation],
        confidence: Double,
        confirmationPhrase: String
    ) {
        self.intent = intent
        self.targets = targets
        self.operations = operations
        self.confidence = confidence
        self.confirmationPhrase = confirmationPhrase
    }

    public enum IntentClass: Sendable {
        case control
        case recallScene
        case query
        case adjust
        case disableSensor(duration: Duration?)
        case enableSensor
        case contextualActivity(name: String)
    }
}

public struct CommandTarget: Sendable {
    public let resourceId: String
    public let resourceType: HueResourceType
    public let displayName: String
}

// MARK: - Bridge operations

public enum HueBridgeOperation: Sendable {
    case setOn(resourceId: String, resourceType: HueResourceType, on: Bool)
    case setBrightness(resourceId: String, brightness: Double)
    case setColorTemperature(resourceId: String, mirek: Int)
    case setColor(resourceId: String, x: Double, y: Double)
    case recallScene(sceneId: String)
    case setSensorEnabled(sensorId: String, sensorType: HueResourceType, enabled: Bool)
    case scheduleSensorReenable(sensorId: String, sensorType: HueResourceType, after: Duration)
}

// MARK: - Activity mapping

public struct ActivityMapping: Codable, Sendable {
    let keyword: String
    public let displayName: String
    let operations: [ActivityOperation]
}

struct ActivityOperation: Codable, Sendable {
    let kind: Kind
    let targetPattern: String?
    let sceneNamePattern: String?
    let brightness: Double?
    let mirek: Int?
    let enabled: Bool?
    let transitionMs: Int?

    enum Kind: String, Codable, Sendable {
        case setLights
        case recallScene
        case setSensors
    }
}

extension ActivityMapping {
    public static let defaults: [ActivityMapping] = [
        ActivityMapping(
            keyword: "movie",
            displayName: "Movie Mode",
            operations: [
                ActivityOperation(kind: .setLights, targetPattern: "living", sceneNamePattern: nil, brightness: 15, mirek: 400, enabled: nil, transitionMs: 1000),
                ActivityOperation(kind: .setSensors, targetPattern: "living", sceneNamePattern: nil, brightness: nil, mirek: nil, enabled: false, transitionMs: nil),
            ]
        ),
        ActivityMapping(
            keyword: "sleep",
            displayName: "Sleep Mode",
            operations: [
                ActivityOperation(kind: .setLights, targetPattern: nil, sceneNamePattern: nil, brightness: 0, mirek: nil, enabled: nil, transitionMs: 2000),
                ActivityOperation(kind: .setSensors, targetPattern: nil, sceneNamePattern: nil, brightness: nil, mirek: nil, enabled: false, transitionMs: nil),
            ]
        ),
        ActivityMapping(
            keyword: "work",
            displayName: "Work Mode",
            operations: [
                ActivityOperation(kind: .setLights, targetPattern: "office", sceneNamePattern: nil, brightness: 100, mirek: 153, enabled: nil, transitionMs: 500),
                ActivityOperation(kind: .setSensors, targetPattern: "office", sceneNamePattern: nil, brightness: nil, mirek: nil, enabled: true, transitionMs: nil),
            ]
        ),
        ActivityMapping(
            keyword: "morning",
            displayName: "Morning",
            operations: [
                ActivityOperation(kind: .recallScene, targetPattern: "bedroom", sceneNamePattern: "Energize", brightness: nil, mirek: nil, enabled: nil, transitionMs: nil),
                ActivityOperation(kind: .setSensors, targetPattern: nil, sceneNamePattern: nil, brightness: nil, mirek: nil, enabled: true, transitionMs: nil),
            ]
        ),
        ActivityMapping(
            keyword: "relax",
            displayName: "Relax",
            operations: [
                ActivityOperation(kind: .recallScene, targetPattern: nil, sceneNamePattern: "Relax", brightness: nil, mirek: nil, enabled: nil, transitionMs: 2000),
            ]
        ),
    ]
}
