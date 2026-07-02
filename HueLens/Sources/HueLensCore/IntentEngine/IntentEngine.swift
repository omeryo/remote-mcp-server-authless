import Foundation
import NaturalLanguage
import SwiftData

// MARK: - Intent engine

public actor IntentEngine {
    private let modelContext: ModelContext
    private var activityMappings: [ActivityMapping]

    public init(modelContext: ModelContext, activityMappings: [ActivityMapping] = ActivityMapping.defaults) {
        self.modelContext = modelContext
        self.activityMappings = activityMappings
    }

    // MARK: - Public entry point

    public func parse(_ input: String) async -> HueLensCommand {
        let normalized = normalize(input)
        let tokens = tokenize(normalized)

        // Stage 1: entity extraction
        let entities = await extractEntities(from: tokens, original: normalized)

        // Stage 2: intent classification
        let intent = classify(tokens: tokens, entities: entities)

        // Stage 3: command construction
        return await buildCommand(intent: intent, entities: entities, original: normalized)
    }

    public func updateActivityMappings(_ mappings: [ActivityMapping]) {
        activityMappings = mappings
    }

    // MARK: - Stage 1: Entity extraction

    private func extractEntities(from tokens: [String], original: String) async -> ExtractedEntities {
        var rooms: [CachedHueResource] = []
        var zones: [CachedHueResource] = []
        var sensors: [CachedHueResource] = []
        var scenes: [CachedHueResource] = []
        var lights: [CachedHueResource] = []

        let allResources = (try? modelContext.fetch(FetchDescriptor<CachedHueResource>())) ?? []

        for resource in allResources {
            let nameLower = resource.name.lowercased()
            let nameTokens = tokenize(nameLower)
            guard nameTokens.contains(where: { tokens.contains($0) || original.contains($0) }) else { continue }

            switch resource.hueResourceType {
            case .room: rooms.append(resource)
            case .zone: zones.append(resource)
            case .motion, .temperature, .lightLevel, .contact: sensors.append(resource)
            case .scene: scenes.append(resource)
            case .light, .groupedLight: lights.append(resource)
            default: break
            }
        }

        let activity = activityMappings.first {
            tokens.contains($0.keyword) || original.localizedCaseInsensitiveContains($0.keyword)
        }

        return ExtractedEntities(
            rooms: rooms,
            zones: zones,
            sensors: sensors,
            scenes: scenes,
            lights: lights,
            activityMapping: activity
        )
    }

    // MARK: - Stage 2: Intent classification

    private func classify(tokens: [String], entities: ExtractedEntities) -> HueLensCommand.IntentClass {
        // Check for activity keywords first
        if let activity = entities.activityMapping {
            return .contextualActivity(name: activity.keyword)
        }

        // Sensor disable/enable
        let disableWords = ["disable", "turn off", "stop", "deactivate", "pause", "suppress"]
        let enableWords = ["enable", "turn on", "activate", "resume", "start"]
        let sensorWords = ["sensor", "motion", "detector", "detection"]

        if !entities.sensors.isEmpty {
            if tokens.contains(where: { w in disableWords.contains(where: { w.contains($0) }) }) ||
                hasBigram(tokens, "turn", "off") && sensorWords.contains(where: tokens.contains) {
                // Check for duration: "for 2 hours", "for 30 minutes"
                let duration = extractDuration(from: tokens)
                return .disableSensor(duration: duration)
            }
            if tokens.contains(where: { w in enableWords.contains(where: { w.contains($0) }) }) {
                return .enableSensor
            }
        }

        // Scene recall
        let recallWords = ["recall", "activate", "set", "use", "switch to", "apply"]
        if !entities.scenes.isEmpty || tokens.contains(where: { recallWords.contains($0) }) {
            return .recallScene
        }

        // Query
        let queryWords = ["what", "is", "are", "status", "state", "level", "how", "brightness"]
        if tokens.contains(where: { queryWords.contains($0) }) {
            return .query
        }

        // Adjust (relative)
        let adjustWords = ["dimmer", "brighter", "warmer", "cooler", "little", "bit", "more", "less"]
        if tokens.contains(where: { adjustWords.contains($0) }) {
            return .adjust
        }

        // Default: direct control
        return .control
    }

    // MARK: - Stage 3: Command construction

    private func buildCommand(
        intent: HueLensCommand.IntentClass,
        entities: ExtractedEntities,
        original: String
    ) async -> HueLensCommand {
        var operations: [HueBridgeOperation] = []
        var targets: [CommandTarget] = []
        var confidence = 0.7
        var confirmationPhrase = "Done."

        switch intent {
        case .contextualActivity(let name):
            if let mapping = entities.activityMapping {
                (operations, targets) = await buildActivityOperations(mapping: mapping)
                confidence = 0.9
                confirmationPhrase = "\(mapping.displayName) activated."
            }

        case .disableSensor(let duration):
            for sensor in entities.sensors {
                operations.append(.setSensorEnabled(
                    sensorId: sensor.resourceId,
                    sensorType: sensor.hueResourceType,
                    enabled: false
                ))
                if let duration {
                    operations.append(.scheduleSensorReenable(
                        sensorId: sensor.resourceId,
                        sensorType: sensor.hueResourceType,
                        after: duration
                    ))
                }
                targets.append(CommandTarget(
                    resourceId: sensor.resourceId,
                    resourceType: sensor.hueResourceType,
                    displayName: sensor.name
                ))
            }
            confidence = 0.95
            let names = targets.map(\.displayName).joined(separator: ", ")
            confirmationPhrase = "Disabled \(names)."

        case .enableSensor:
            for sensor in entities.sensors {
                operations.append(.setSensorEnabled(
                    sensorId: sensor.resourceId,
                    sensorType: sensor.hueResourceType,
                    enabled: true
                ))
                targets.append(CommandTarget(
                    resourceId: sensor.resourceId,
                    resourceType: sensor.hueResourceType,
                    displayName: sensor.name
                ))
            }
            confidence = 0.95
            confirmationPhrase = "Enabled sensors."

        case .recallScene:
            for scene in entities.scenes {
                operations.append(.recallScene(sceneId: scene.resourceId))
                targets.append(CommandTarget(
                    resourceId: scene.resourceId,
                    resourceType: .scene,
                    displayName: scene.name
                ))
            }
            confidence = entities.scenes.isEmpty ? 0.3 : 0.9
            confirmationPhrase = "Scene activated."

        case .control:
            let onIntent = extractOnOff(from: tokenize(original))
            let allTargets = entities.lights + entities.rooms.compactMap { _ in Optional<CachedHueResource>.none }
            for light in entities.lights {
                if let on = onIntent {
                    operations.append(.setOn(
                        resourceId: light.resourceId,
                        resourceType: light.hueResourceType,
                        on: on
                    ))
                }
                targets.append(CommandTarget(
                    resourceId: light.resourceId,
                    resourceType: light.hueResourceType,
                    displayName: light.name
                ))
            }
            _ = allTargets
            confidence = 0.8
            confirmationPhrase = "Done."

        case .adjust:
            let tokens = tokenize(original)
            let delta = tokens.contains("brighter") ? 20.0 : (tokens.contains("dimmer") ? -20.0 : 0.0)
            for light in entities.lights {
                let current = light.brightness ?? 50.0
                let newBrightness = max(1, min(100, current + delta))
                operations.append(.setBrightness(resourceId: light.resourceId, brightness: newBrightness))
            }
            confidence = 0.75
            confirmationPhrase = "Adjusted."

        case .query:
            confidence = 0.85
            let state = entities.lights.first.map { "\($0.name) is \($0.isOn == true ? "on" : "off")" } ?? "Unknown state."
            confirmationPhrase = state
        }

        return HueLensCommand(
            intent: intent,
            targets: targets,
            operations: operations,
            confidence: confidence,
            confirmationPhrase: confirmationPhrase
        )
    }

    // MARK: - Activity operations builder

    private func buildActivityOperations(mapping: ActivityMapping) async -> ([HueBridgeOperation], [CommandTarget]) {
        var operations: [HueBridgeOperation] = []
        var targets: [CommandTarget] = []
        let allResources = (try? modelContext.fetch(FetchDescriptor<CachedHueResource>())) ?? []

        for op in mapping.operations {
            let matchingResources = allResources.filter { resource in
                guard let pattern = op.targetPattern else { return true }
                return resource.name.localizedCaseInsensitiveContains(pattern) ||
                    (resource.roomName?.localizedCaseInsensitiveContains(pattern) ?? false)
            }

            switch op.kind {
            case .setLights:
                for resource in matchingResources where resource.hueResourceType == .light || resource.hueResourceType == .groupedLight {
                    if let brightness = op.brightness {
                        if brightness == 0 {
                            operations.append(.setOn(resourceId: resource.resourceId, resourceType: resource.hueResourceType, on: false))
                        } else {
                            operations.append(.setOn(resourceId: resource.resourceId, resourceType: resource.hueResourceType, on: true))
                            operations.append(.setBrightness(resourceId: resource.resourceId, brightness: brightness))
                        }
                    }
                    if let mirek = op.mirek {
                        operations.append(.setColorTemperature(resourceId: resource.resourceId, mirek: mirek))
                    }
                    targets.append(CommandTarget(resourceId: resource.resourceId, resourceType: resource.hueResourceType, displayName: resource.name))
                }

            case .setSensors:
                let enabled = op.enabled ?? true
                for resource in matchingResources where [.motion, .temperature, .lightLevel, .contact].contains(resource.hueResourceType) {
                    operations.append(.setSensorEnabled(sensorId: resource.resourceId, sensorType: resource.hueResourceType, enabled: enabled))
                    targets.append(CommandTarget(resourceId: resource.resourceId, resourceType: resource.hueResourceType, displayName: resource.name))
                }

            case .recallScene:
                for resource in matchingResources where resource.hueResourceType == .scene {
                    if let pattern = op.sceneNamePattern,
                       resource.name.localizedCaseInsensitiveContains(pattern) {
                        operations.append(.recallScene(sceneId: resource.resourceId))
                        targets.append(CommandTarget(resourceId: resource.resourceId, resourceType: .scene, displayName: resource.name))
                    }
                }
            }
        }

        return (operations, targets)
    }

    // MARK: - NL helpers

    private func normalize(_ input: String) -> String {
        input.lowercased()
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: ".", with: "")
    }

    private func tokenize(_ input: String) -> [String] {
        let tagger = NLTagger(tagSchemes: [.lemma])
        tagger.string = input
        var tokens: [String] = []
        tagger.enumerateTags(in: input.startIndex..<input.endIndex, unit: .word, scheme: .lemma) { tag, range in
            let lemma = tag?.rawValue ?? String(input[range])
            tokens.append(lemma.lowercased())
            return true
        }
        return tokens
    }

    private func hasBigram(_ tokens: [String], _ first: String, _ second: String) -> Bool {
        for i in 0..<(tokens.count - 1) {
            if tokens[i] == first && tokens[i + 1] == second { return true }
        }
        return false
    }

    private func extractOnOff(from tokens: [String]) -> Bool? {
        let onWords = ["on", "enable", "turn", "activate"]
        let offWords = ["off", "disable", "deactivate"]
        if tokens.contains(where: { offWords.contains($0) }) { return false }
        if tokens.contains(where: { onWords.contains($0) }) { return true }
        return nil
    }

    private func extractDuration(from tokens: [String]) -> Duration? {
        for (i, token) in tokens.enumerated() {
            if let value = Double(token), i + 1 < tokens.count {
                let unit = tokens[i + 1]
                if unit.hasPrefix("hour") { return .seconds(value * 3600) }
                if unit.hasPrefix("minute") || unit.hasPrefix("min") { return .seconds(value * 60) }
            }
        }
        return nil
    }
}

// MARK: - Extracted entities

private struct ExtractedEntities {
    let rooms: [CachedHueResource]
    let zones: [CachedHueResource]
    let sensors: [CachedHueResource]
    let scenes: [CachedHueResource]
    let lights: [CachedHueResource]
    let activityMapping: ActivityMapping?
}
