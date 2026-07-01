import Foundation

// MARK: - Room

struct HueRoomResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    var metadata: HueRoomMetadata?
    var children: [HueResourceRef]?
    var services: [HueResourceRef]?

    enum CodingKeys: String, CodingKey {
        case id, metadata, children, services
        case idV1 = "id_v1"
    }
}

struct HueRoomMetadata: Codable, Sendable, Hashable {
    var name: String?
    var archetype: HueRoomArchetype?
}

enum HueRoomArchetype: String, Codable, Sendable, Hashable, CaseIterable {
    case livingRoom = "living_room"
    case kitchen
    case dining
    case bedroom
    case kidsBedroom = "kids_bedroom"
    case bathroom
    case nursery
    case recreation
    case office
    case gym
    case hallway
    case toilet
    case frontDoor = "front_door"
    case garage
    case terrace
    case garden
    case driveway
    case carport
    case home
    case downstairs
    case upstairs
    case topFloor = "top_floor"
    case attic
    case guestRoom = "guest_room"
    case staircase
    case lounge
    case manCave = "man_cave"
    case computer
    case studio
    case music
    case tv
    case reading
    case closet
    case storage
    case laundryRoom = "laundry_room"
    case balcony
    case porch
    case barbecue
    case pool
    case other

    var displayName: String {
        rawValue.replacingOccurrences(of: "_", with: " ").capitalized
    }

    var systemIconName: String {
        switch self {
        case .livingRoom: "sofa"
        case .kitchen: "fork.knife"
        case .dining: "fork.knife.circle"
        case .bedroom, .kidsBedroom, .nursery, .guestRoom: "bed.double"
        case .bathroom, .toilet: "bathtub"
        case .office, .computer, .studio: "desktopcomputer"
        case .gym: "figure.run"
        case .hallway, .staircase: "arrow.up.right"
        case .garage, .carport, .driveway: "car.garage"
        case .garden, .terrace, .balcony, .porch, .barbecue: "leaf"
        case .pool: "water.waves"
        case .tv: "tv"
        case .music: "music.note"
        default: "house"
        }
    }
}

// MARK: - Zone

struct HueZoneResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    var metadata: HueZoneMetadata?
    var children: [HueResourceRef]?
    var services: [HueResourceRef]?

    enum CodingKeys: String, CodingKey {
        case id, metadata, children, services
        case idV1 = "id_v1"
    }
}

struct HueZoneMetadata: Codable, Sendable, Hashable {
    var name: String?
    var archetype: String?
}

// MARK: - Scene

struct HueSceneResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    var metadata: HueSceneMetadata?
    var group: HueResourceRef?
    var actions: [HueSceneAction]?
    var speed: Double?
    var autoDynamic: Bool?
    var status: HueSceneStatus?
    var palette: HueScenePalette?

    enum CodingKeys: String, CodingKey {
        case id, metadata, group, actions, speed, status, palette
        case idV1 = "id_v1"
        case autoDynamic = "auto_dynamic"
    }
}

struct HueSceneMetadata: Codable, Sendable, Hashable {
    var name: String?
    var image: HueResourceRef?
    var appdata: String?
}

struct HueSceneAction: Codable, Sendable, Hashable {
    var target: HueResourceRef?
    var action: HueSceneActionBody?
}

struct HueSceneActionBody: Codable, Sendable, Hashable {
    var on: HueOnState?
    var dimming: HueDimming?
    var colorTemperature: HueColorTemperature?
    var color: HueColor?
    var effects: HueEffects?
    var gradient: HueGradient?

    enum CodingKeys: String, CodingKey {
        case on, dimming, color, effects, gradient
        case colorTemperature = "color_temperature"
    }
}

struct HueSceneStatus: Codable, Sendable, Hashable {
    var active: String?
    var current: String?
}

struct HueScenePalette: Codable, Sendable, Hashable {
    var color: [HueScenePaletteColor]?
    var dimming: [HueDimming]?
    var colorTemperature: [HueScenePaletteCT]?

    enum CodingKeys: String, CodingKey {
        case color, dimming
        case colorTemperature = "color_temperature"
    }

    struct HueScenePaletteColor: Codable, Sendable, Hashable {
        var color: HueColor?
        var dimming: HueDimming?
    }

    struct HueScenePaletteCT: Codable, Sendable, Hashable {
        var colorTemperature: HueColorTemperature?
        var dimming: HueDimming?

        enum CodingKeys: String, CodingKey {
            case dimming
            case colorTemperature = "color_temperature"
        }
    }
}

// MARK: - Smart scene

struct HueSmartSceneResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    var metadata: HueSceneMetadata?
    var group: HueResourceRef?
    var weekTimeslots: [HueSmartSceneTimeslot]?
    var activeTiming: HueSmartSceneActiveTiming?
    var state: String?

    enum CodingKeys: String, CodingKey {
        case id, metadata, group, state
        case idV1 = "id_v1"
        case weekTimeslots = "week_timeslots"
        case activeTiming = "active_timing"
    }
}

struct HueSmartSceneTimeslot: Codable, Sendable, Hashable {
    var timeslots: [HueSmartSceneSlot]?
    var recurrence: [String]?
}

struct HueSmartSceneSlot: Codable, Sendable, Hashable {
    var startTime: HueSmartSceneTime?
    var target: HueResourceRef?

    enum CodingKeys: String, CodingKey {
        case startTime = "start_time"
        case target
    }
}

struct HueSmartSceneTime: Codable, Sendable, Hashable {
    var kind: String?
    var time: HueSmartSceneTimeValue?
}

struct HueSmartSceneTimeValue: Codable, Sendable, Hashable {
    var hour: Int?
    var minute: Int?
    var second: Int?
}

struct HueSmartSceneActiveTiming: Codable, Sendable, Hashable {
    var timeslot: HueSmartSceneTimeslotRef?
}

struct HueSmartSceneTimeslotRef: Codable, Sendable, Hashable {
    var dayOfWeek: [String]?

    enum CodingKeys: String, CodingKey {
        case dayOfWeek = "day_of_week"
    }
}
