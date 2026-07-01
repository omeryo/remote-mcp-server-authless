import Foundation

// MARK: - Motion sensor

struct HueMotionResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    let owner: HueResourceRef?
    var enabled: Bool?
    var motion: HueMotionState?
    var sensitivity: HueSensitivity?

    enum CodingKeys: String, CodingKey {
        case id, owner, enabled, motion, sensitivity
        case idV1 = "id_v1"
    }
}

struct HueMotionState: Codable, Sendable, Hashable {
    var motion: Bool
    var motionValid: Bool?
    var motionReport: HueMotionReport?

    enum CodingKeys: String, CodingKey {
        case motion
        case motionValid = "motion_valid"
        case motionReport = "motion_report"
    }
}

struct HueMotionReport: Codable, Sendable, Hashable {
    var changed: String?
    var motion: Bool?
}

struct HueSensitivity: Codable, Sendable, Hashable {
    var status: String?
    var sensitivity: Int?
    var sensitivityMax: Int?

    enum CodingKeys: String, CodingKey {
        case status, sensitivity
        case sensitivityMax = "sensitivity_max"
    }
}

// MARK: - Temperature sensor

struct HueTemperatureResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    let owner: HueResourceRef?
    var enabled: Bool?
    var temperature: HueTemperatureState?

    enum CodingKeys: String, CodingKey {
        case id, owner, enabled, temperature
        case idV1 = "id_v1"
    }
}

struct HueTemperatureState: Codable, Sendable, Hashable {
    var temperature: Double?
    var temperatureValid: Bool?
    var temperatureReport: HueTemperatureReport?

    enum CodingKeys: String, CodingKey {
        case temperature
        case temperatureValid = "temperature_valid"
        case temperatureReport = "temperature_report"
    }

    var celsius: Double? { temperature.map { $0 / 100.0 } }
    var fahrenheit: Double? { celsius.map { $0 * 9 / 5 + 32 } }
}

struct HueTemperatureReport: Codable, Sendable, Hashable {
    var changed: String?
    var temperature: Double?
}

// MARK: - Light level sensor

struct HueLightLevelResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    let owner: HueResourceRef?
    var enabled: Bool?
    var light: HueLightLevelState?

    enum CodingKeys: String, CodingKey {
        case id, owner, enabled, light
        case idV1 = "id_v1"
    }
}

struct HueLightLevelState: Codable, Sendable, Hashable {
    var lightLevel: Int?
    var lightLevelValid: Bool?
    var lightLevelReport: HueLightLevelReport?

    enum CodingKeys: String, CodingKey {
        case lightLevel = "light_level"
        case lightLevelValid = "light_level_valid"
        case lightLevelReport = "light_level_report"
    }

    var lux: Double? {
        guard let ll = lightLevel else { return nil }
        return pow(10.0, (Double(ll) - 1.0) / 10000.0)
    }
}

struct HueLightLevelReport: Codable, Sendable, Hashable {
    var changed: String?
    var lightLevel: Int?

    enum CodingKeys: String, CodingKey {
        case changed
        case lightLevel = "light_level"
    }
}

// MARK: - Contact sensor

struct HueContactResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    let owner: HueResourceRef?
    var enabled: Bool?
    var contact: HueContactState?

    enum CodingKeys: String, CodingKey {
        case id, owner, enabled, contact
        case idV1 = "id_v1"
    }
}

struct HueContactState: Codable, Sendable, Hashable {
    var contactReport: HueContactReport?

    enum CodingKeys: String, CodingKey {
        case contactReport = "contact_report"
    }
}

struct HueContactReport: Codable, Sendable, Hashable {
    var changed: String?
    var state: String?
}

// MARK: - Button

struct HueButtonResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    let owner: HueResourceRef?
    var metadata: HueButtonMetadata?
    var button: HueButtonState?
    var eventValues: [HueButtonEvent]?

    enum CodingKeys: String, CodingKey {
        case id, owner, metadata, button
        case idV1 = "id_v1"
        case eventValues = "event_values"
    }
}

struct HueButtonMetadata: Codable, Sendable, Hashable {
    var controlId: Int?

    enum CodingKeys: String, CodingKey {
        case controlId = "control_id"
    }
}

struct HueButtonState: Codable, Sendable, Hashable {
    var lastEvent: HueButtonEvent?
    var buttonReport: HueButtonReport?
    var repeatInterval: Int?
    var eventValues: [HueButtonEvent]?

    enum CodingKeys: String, CodingKey {
        case lastEvent = "last_event"
        case buttonReport = "button_report"
        case repeatInterval = "repeat_interval"
        case eventValues = "event_values"
    }
}

struct HueButtonReport: Codable, Sendable, Hashable {
    var updated: String?
    var event: HueButtonEvent?
}

enum HueButtonEvent: String, Codable, Sendable, Hashable, CaseIterable {
    case initialPress = "initial_press"
    case repeating = "repeat"
    case shortRelease = "short_release"
    case longRelease = "long_release"
    case doubleShortRelease = "double_short_release"
    case longPress = "long_press"

    var displayName: String {
        switch self {
        case .initialPress: "Initial Press"
        case .repeating: "Repeating"
        case .shortRelease: "Short Release"
        case .longRelease: "Long Release"
        case .doubleShortRelease: "Double Short Release"
        case .longPress: "Long Press"
        }
    }
}

// MARK: - Tamper

struct HueTamperResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    let owner: HueResourceRef?
    var tamper: [HueTamperReport]?

    enum CodingKeys: String, CodingKey {
        case id, owner, tamper
        case idV1 = "id_v1"
    }
}

struct HueTamperReport: Codable, Sendable, Hashable {
    var source: String?
    var state: String?
    var changed: String?
}

// MARK: - Camera motion

struct HueCameraMotionResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    let owner: HueResourceRef?
    var enabled: Bool?
    var motion: HueMotionState?

    enum CodingKeys: String, CodingKey {
        case id, owner, enabled, motion
        case idV1 = "id_v1"
    }
}
