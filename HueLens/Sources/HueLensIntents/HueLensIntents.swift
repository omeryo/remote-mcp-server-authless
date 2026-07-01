import AppIntents
import SwiftData
import HueLensCore

// MARK: - Sensor entity

struct HueSensorEntity: AppEntity {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Hue Sensor")
    static var defaultQuery = HueSensorQuery()

    let id: String
    let displayRepresentation: DisplayRepresentation

    init(resource: CachedHueResource) {
        self.id = resource.resourceId
        self.displayRepresentation = DisplayRepresentation(
            title: "\(resource.name)",
            subtitle: "\(resource.roomName ?? resource.resourceType)"
        )
    }
}

struct HueSensorQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [HueSensorEntity] {
        let container = try HueLensSchema.makeContainer()
        let context = ModelContext(container)
        let sensorTypes = ["motion", "temperature", "light_level", "contact"]
        let all = try context.fetch(FetchDescriptor<CachedHueResource>())
        return all
            .filter { sensorTypes.contains($0.resourceType) && identifiers.contains($0.resourceId) }
            .map { HueSensorEntity(resource: $0) }
    }

    func suggestedEntities() async throws -> [HueSensorEntity] {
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

struct HueLightEntity: AppEntity {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Hue Light")
    static var defaultQuery = HueLightQuery()

    let id: String
    let displayRepresentation: DisplayRepresentation

    init(resource: CachedHueResource) {
        self.id = resource.resourceId
        self.displayRepresentation = DisplayRepresentation(
            title: "\(resource.name)",
            subtitle: "\(resource.roomName ?? "")"
        )
    }
}

struct HueLightQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [HueLightEntity] {
        let container = try HueLensSchema.makeContainer()
        let context = ModelContext(container)
        let lightTypes = ["light", "grouped_light"]
        let all = try context.fetch(FetchDescriptor<CachedHueResource>())
        return all
            .filter { lightTypes.contains($0.resourceType) && identifiers.contains($0.resourceId) }
            .map { HueLightEntity(resource: $0) }
    }

    func suggestedEntities() async throws -> [HueLightEntity] {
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

struct HueSceneEntity: AppEntity {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Hue Scene")
    static var defaultQuery = HueSceneQuery()

    let id: String
    let displayRepresentation: DisplayRepresentation

    init(resource: CachedHueResource) {
        self.id = resource.resourceId
        self.displayRepresentation = DisplayRepresentation(title: "\(resource.name)")
    }
}

struct HueSceneQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [HueSceneEntity] {
        let container = try HueLensSchema.makeContainer()
        let context = ModelContext(container)
        let all = try context.fetch(FetchDescriptor<CachedHueResource>())
        return all
            .filter { $0.resourceType == "scene" && identifiers.contains($0.resourceId) }
            .map { HueSceneEntity(resource: $0) }
    }

    func suggestedEntities() async throws -> [HueSceneEntity] {
        let container = try HueLensSchema.makeContainer()
        let context = ModelContext(container)
        let all = try context.fetch(FetchDescriptor<CachedHueResource>())
        return all
            .filter { $0.resourceType == "scene" }
            .map { HueSceneEntity(resource: $0) }
    }
}

// MARK: - Disable sensor intent

struct DisableSensorIntent: AppIntent {
    static var title: LocalizedStringResource = "Disable Motion Sensor"
    static var description = IntentDescription("Disables a Hue motion sensor so it won't trigger lights.")

    @Parameter(title: "Sensor")
    var sensor: HueSensorEntity

    @Parameter(title: "Duration (minutes)", default: nil)
    var durationMinutes: Int?

    static var parameterSummary: some ParameterSummary {
        When(\.$durationMinutes, .hasAnyValue) {
            Summary("Disable \(\.$sensor) for \(\.$durationMinutes) minutes")
        } otherwise: {
            Summary("Disable \(\.$sensor)")
        }
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let duration: Duration? = durationMinutes.map { .seconds($0 * 60) }
        try await SiriCommandBridge.shared.disableSensor(id: sensor.id, duration: duration)
        let message = durationMinutes != nil
            ? "Disabled \(sensor.displayRepresentation.title) for \(durationMinutes!) minutes."
            : "Disabled \(sensor.displayRepresentation.title)."
        return .result(dialog: IntentDialog(stringLiteral: message))
    }
}

// MARK: - Enable sensor intent

struct EnableSensorIntent: AppIntent {
    static var title: LocalizedStringResource = "Enable Motion Sensor"
    static var description = IntentDescription("Enables a Hue motion sensor.")

    @Parameter(title: "Sensor")
    var sensor: HueSensorEntity

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await SiriCommandBridge.shared.enableSensor(id: sensor.id)
        return .result(dialog: "Enabled \(sensor.displayRepresentation.title).")
    }
}

// MARK: - Control light intent

struct ControlLightIntent: AppIntent {
    static var title: LocalizedStringResource = "Control Hue Light"
    static var description = IntentDescription("Turn a Hue light on or off, or set its brightness.")

    @Parameter(title: "Light")
    var light: HueLightEntity

    @Parameter(title: "Action")
    var action: LightAction

    @Parameter(title: "Brightness", default: nil)
    var brightness: Int?

    enum LightAction: String, AppEnum {
        case on, off, toggle
        static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Action")
        static var caseDisplayRepresentations: [LightAction: DisplayRepresentation] = [
            .on: "Turn On", .off: "Turn Off", .toggle: "Toggle",
        ]
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await SiriCommandBridge.shared.controlLight(
            id: light.id,
            action: action,
            brightness: brightness.map { Double($0) }
        )
        return .result(dialog: "Done.")
    }
}

// MARK: - Recall scene intent

struct RecallSceneIntent: AppIntent {
    static var title: LocalizedStringResource = "Activate Hue Scene"
    static var description = IntentDescription("Activates a Hue lighting scene.")

    @Parameter(title: "Scene")
    var scene: HueSceneEntity

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await SiriCommandBridge.shared.recallScene(id: scene.id)
        return .result(dialog: "Activating \(scene.displayRepresentation.title).")
    }
}

// MARK: - Contextual activity intent

struct ContextualActivityIntent: AppIntent {
    static var title: LocalizedStringResource = "HueLens Activity"
    static var description = IntentDescription("Describe an activity and HueLens will configure your lights accordingly.")

    @Parameter(title: "Activity", requestValueDialog: "What activity do you want to set up?")
    var activity: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let result = try await SiriCommandBridge.shared.runActivity(activity)
        return .result(dialog: IntentDialog(stringLiteral: result))
    }
}

// MARK: - Shortcuts provider

struct HueLensShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: DisableSensorIntent(),
            phrases: [
                "Disable \(\.$sensor) in HueLens",
                "Turn off \(\.$sensor) sensor in HueLens",
                "Stop \(\.$sensor) in HueLens",
            ],
            shortTitle: "Disable Sensor",
            systemImageName: "sensor.fill"
        )
        AppShortcut(
            intent: EnableSensorIntent(),
            phrases: [
                "Enable \(\.$sensor) in HueLens",
                "Turn on \(\.$sensor) sensor in HueLens",
            ],
            shortTitle: "Enable Sensor",
            systemImageName: "sensor"
        )
        AppShortcut(
            intent: ContextualActivityIntent(),
            phrases: [
                "Movie time in HueLens",
                "Good night in HueLens",
                "I'm heading to bed in HueLens",
                "Work mode in HueLens",
            ],
            shortTitle: "Activity Mode",
            systemImageName: "theatermasks"
        )
        AppShortcut(
            intent: RecallSceneIntent(),
            phrases: [
                "Activate \(\.$scene) in HueLens",
                "Set \(\.$scene) scene in HueLens",
            ],
            shortTitle: "Scene",
            systemImageName: "theatermasks.fill"
        )
    }
}
