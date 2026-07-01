import AppIntents
import SwiftData
import HueLensCore

// Registers this package's intents with the App Intents metadata extractor.
// The app target must list this in its AppIntentsPackage.includedPackages.
public struct HueLensIntentsPackage: AppIntentsPackage {}

// MARK: - Sensor entity

public struct HueSensorEntity: AppEntity {
    public static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Hue Sensor")
    public static var defaultQuery = HueSensorQuery()

    public let id: String
    public let displayRepresentation: DisplayRepresentation

    init(resource: CachedHueResource) {
        self.id = resource.resourceId
        self.displayRepresentation = DisplayRepresentation(
            title: "\(resource.name)",
            subtitle: "\(resource.roomName ?? resource.resourceType)"
        )
    }
}

public struct HueSensorQuery: EntityQuery {
    public init() {}

    public func entities(for identifiers: [String]) async throws -> [HueSensorEntity] {
        let container = try HueLensSchema.makeContainer()
        let context = ModelContext(container)
        let sensorTypes = ["motion", "temperature", "light_level", "contact"]
        let all = try context.fetch(FetchDescriptor<CachedHueResource>())
        return all
            .filter { sensorTypes.contains($0.resourceType) && identifiers.contains($0.resourceId) }
            .map { HueSensorEntity(resource: $0) }
    }

    public func suggestedEntities() async throws -> [HueSensorEntity] {
        let container = try HueLensSchema.makeContainer()
        let context = ModelContext(container)
        let sensorTypes = ["motion", "temperature", "light_level", "contact"]
        let all = try context.fetch(FetchDescriptor<CachedHueResource>())
        return all
            .filter { sensorTypes.contains($0.resourceType) }
            .map { HueSensorEntity(resource: $0) }
    }
}

// MARK: - Light entity

public struct HueLightEntity: AppEntity {
    public static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Hue Light")
    public static var defaultQuery = HueLightQuery()

    public let id: String
    public let displayRepresentation: DisplayRepresentation

    init(resource: CachedHueResource) {
        self.id = resource.resourceId
        self.displayRepresentation = DisplayRepresentation(
            title: "\(resource.name)",
            subtitle: "\(resource.roomName ?? "")"
        )
    }
}

public struct HueLightQuery: EntityQuery {
    public init() {}

    public func entities(for identifiers: [String]) async throws -> [HueLightEntity] {
        let container = try HueLensSchema.makeContainer()
        let context = ModelContext(container)
        let lightTypes = ["light", "grouped_light"]
        let all = try context.fetch(FetchDescriptor<CachedHueResource>())
        return all
            .filter { lightTypes.contains($0.resourceType) && identifiers.contains($0.resourceId) }
            .map { HueLightEntity(resource: $0) }
    }

    public func suggestedEntities() async throws -> [HueLightEntity] {
        let container = try HueLensSchema.makeContainer()
        let context = ModelContext(container)
        let lightTypes = ["light", "grouped_light"]
        let all = try context.fetch(FetchDescriptor<CachedHueResource>())
        return all
            .filter { lightTypes.contains($0.resourceType) }
            .map { HueLightEntity(resource: $0) }
    }
}

// MARK: - Scene entity

public struct HueSceneEntity: AppEntity {
    public static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Hue Scene")
    public static var defaultQuery = HueSceneQuery()

    public let id: String
    public let displayRepresentation: DisplayRepresentation

    init(resource: CachedHueResource) {
        self.id = resource.resourceId
        self.displayRepresentation = DisplayRepresentation(title: "\(resource.name)")
    }
}

public struct HueSceneQuery: EntityQuery {
    public init() {}

    public func entities(for identifiers: [String]) async throws -> [HueSceneEntity] {
        let container = try HueLensSchema.makeContainer()
        let context = ModelContext(container)
        let all = try context.fetch(FetchDescriptor<CachedHueResource>())
        return all
            .filter { $0.resourceType == "scene" && identifiers.contains($0.resourceId) }
            .map { HueSceneEntity(resource: $0) }
    }

    public func suggestedEntities() async throws -> [HueSceneEntity] {
        let container = try HueLensSchema.makeContainer()
        let context = ModelContext(container)
        let all = try context.fetch(FetchDescriptor<CachedHueResource>())
        return all
            .filter { $0.resourceType == "scene" }
            .map { HueSceneEntity(resource: $0) }
    }
}

// MARK: - Disable sensor intent

public struct DisableSensorIntent: AppIntent {
    public static var title: LocalizedStringResource = "Disable Motion Sensor"
    public static var description = IntentDescription("Disables a Hue motion sensor so it won't trigger lights.")

    @Parameter(title: "Sensor")
    public var sensor: HueSensorEntity

    @Parameter(title: "Duration (minutes)", default: nil)
    public var durationMinutes: Int?

    public init() {}

    public static var parameterSummary: some ParameterSummary {
        When(\.$durationMinutes, .hasAnyValue) {
            Summary("Disable \(\.$sensor) for \(\.$durationMinutes) minutes")
        } otherwise: {
            Summary("Disable \(\.$sensor)")
        }
    }

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let duration: Duration? = durationMinutes.map { .seconds($0 * 60) }
        try await SiriCommandBridge.shared.disableSensor(id: sensor.id, duration: duration)
        let message = durationMinutes != nil
            ? "Disabled \(sensor.displayRepresentation.title) for \(durationMinutes!) minutes."
            : "Disabled \(sensor.displayRepresentation.title)."
        return .result(dialog: IntentDialog(stringLiteral: message))
    }
}

// MARK: - Enable sensor intent

public struct EnableSensorIntent: AppIntent {
    public static var title: LocalizedStringResource = "Enable Motion Sensor"
    public static var description = IntentDescription("Enables a Hue motion sensor.")

    @Parameter(title: "Sensor")
    public var sensor: HueSensorEntity

    public init() {}

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        try await SiriCommandBridge.shared.enableSensor(id: sensor.id)
        return .result(dialog: "Enabled \(sensor.displayRepresentation.title).")
    }
}

// MARK: - Control light intent

public struct ControlLightIntent: AppIntent {
    public static var title: LocalizedStringResource = "Control Hue Light"
    public static var description = IntentDescription("Turn a Hue light on or off, or set its brightness.")

    @Parameter(title: "Light")
    public var light: HueLightEntity

    @Parameter(title: "Action")
    public var action: LightAction

    @Parameter(title: "Brightness", default: nil)
    public var brightness: Int?

    public init() {}

    public enum LightAction: String, AppEnum {
        case on, off, toggle
        public static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Action")
        public static var caseDisplayRepresentations: [LightAction: DisplayRepresentation] = [
            .on: "Turn On", .off: "Turn Off", .toggle: "Toggle",
        ]
    }

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        try await SiriCommandBridge.shared.controlLight(
            id: light.id,
            action: action,
            brightness: brightness.map { Double($0) }
        )
        return .result(dialog: "Done.")
    }
}

// MARK: - Recall scene intent

public struct RecallSceneIntent: AppIntent {
    public static var title: LocalizedStringResource = "Activate Hue Scene"
    public static var description = IntentDescription("Activates a Hue lighting scene.")

    @Parameter(title: "Scene")
    public var scene: HueSceneEntity

    public init() {}

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        try await SiriCommandBridge.shared.recallScene(id: scene.id)
        return .result(dialog: "Activating \(scene.displayRepresentation.title).")
    }
}

// MARK: - Contextual activity intent

public struct ContextualActivityIntent: AppIntent {
    public static var title: LocalizedStringResource = "HueLens Activity"
    public static var description = IntentDescription("Describe an activity and HueLens will configure your lights accordingly.")

    @Parameter(title: "Activity", requestValueDialog: "What activity do you want to set up?")
    public var activity: String

    public init() {}

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let result = try await SiriCommandBridge.shared.runActivity(activity)
        return .result(dialog: IntentDialog(stringLiteral: result))
    }
}
