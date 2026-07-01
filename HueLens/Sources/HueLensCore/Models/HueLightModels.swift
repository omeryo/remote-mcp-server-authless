import Foundation

// MARK: - Light resource

struct HueLightResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    let owner: HueResourceRef?
    let metadata: HueLightMetadata?
    var on: HueOnState?
    var dimming: HueDimming?
    var dimmingDelta: HueDimmingDelta?
    var colorTemperature: HueColorTemperature?
    var colorTemperatureDelta: HueColorTemperatureDelta?
    var color: HueColor?
    var dynamics: HueDynamics?
    var alert: HueAlert?
    var signaling: HueSignaling?
    var mode: String?
    var gradient: HueGradient?
    var effects: HueEffects?
    var effectsV2: HueEffectsV2?
    var identify: HueIdentify?
    var powerup: HuePowerup?

    enum CodingKeys: String, CodingKey {
        case id, owner, metadata, on, dimming, color, dynamics, alert, signaling, mode, gradient, effects, identify, powerup
        case idV1 = "id_v1"
        case dimmingDelta = "dimming_delta"
        case colorTemperature = "color_temperature"
        case colorTemperatureDelta = "color_temperature_delta"
        case effectsV2 = "effects_v2"
    }
}

struct HueLightMetadata: Codable, Sendable, Hashable {
    let name: String?
    let archetype: String?
    let fixedMired: Int?
    let function: String?

    enum CodingKeys: String, CodingKey {
        case name, archetype, function
        case fixedMired = "fixed_mired"
    }
}

// MARK: - Grouped light

struct HueGroupedLightResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    let owner: HueResourceRef?
    var on: HueOnState?
    var dimming: HueDimming?
    var dimmingDelta: HueDimmingDelta?
    var colorTemperature: HueColorTemperature?
    var colorTemperatureDelta: HueColorTemperatureDelta?
    var color: HueColor?
    var dynamics: HueDynamics?
    var alert: HueAlert?
    var signaling: HueSignaling?

    enum CodingKeys: String, CodingKey {
        case id, owner, on, dimming, color, dynamics, alert, signaling
        case idV1 = "id_v1"
        case dimmingDelta = "dimming_delta"
        case colorTemperature = "color_temperature"
        case colorTemperatureDelta = "color_temperature_delta"
    }
}

// MARK: - Shared light state models

struct HueOnState: Codable, Sendable, Hashable {
    var on: Bool
}

struct HueDimming: Codable, Sendable, Hashable {
    var brightness: Double
    var minDimLevel: Double?

    enum CodingKeys: String, CodingKey {
        case brightness
        case minDimLevel = "min_dim_level"
    }
}

struct HueDimmingDelta: Codable, Sendable, Hashable {
    var action: String?
    var brightnessDelta: Double?

    enum CodingKeys: String, CodingKey {
        case action
        case brightnessDelta = "brightness_delta"
    }
}

struct HueColorTemperature: Codable, Sendable, Hashable {
    var mirek: Int?
    var mirekValid: Bool?
    var mirekSchema: HueMirekSchema?

    enum CodingKeys: String, CodingKey {
        case mirek
        case mirekValid = "mirek_valid"
        case mirekSchema = "mirek_schema"
    }

    var kelvin: Int? {
        guard let m = mirek, m > 0 else { return nil }
        return Int(1_000_000 / m)
    }
}

struct HueMirekSchema: Codable, Sendable, Hashable {
    let mirekMinimum: Int
    let mirekMaximum: Int

    enum CodingKeys: String, CodingKey {
        case mirekMinimum = "mirek_minimum"
        case mirekMaximum = "mirek_maximum"
    }
}

struct HueColorTemperatureDelta: Codable, Sendable, Hashable {
    var action: String?
    var mirekDelta: Int?

    enum CodingKeys: String, CodingKey {
        case action
        case mirekDelta = "mirek_delta"
    }
}

struct HueColor: Codable, Sendable, Hashable {
    var xy: HueCIEXY
    var gamutType: String?
    var gamut: HueColorGamut?

    enum CodingKeys: String, CodingKey {
        case xy
        case gamutType = "gamut_type"
        case gamut
    }
}

struct HueCIEXY: Codable, Sendable, Hashable {
    var x: Double
    var y: Double
}

struct HueColorGamut: Codable, Sendable, Hashable {
    let red: HueCIEXY
    let green: HueCIEXY
    let blue: HueCIEXY
}

struct HueDynamics: Codable, Sendable, Hashable {
    var status: String?
    var statusValues: [String]?
    var speed: Double?
    var speedValid: Bool?

    enum CodingKeys: String, CodingKey {
        case status
        case statusValues = "status_values"
        case speed
        case speedValid = "speed_valid"
    }
}

struct HueAlert: Codable, Sendable, Hashable {
    var action: String?
    var actionValues: [String]?

    enum CodingKeys: String, CodingKey {
        case action
        case actionValues = "action_values"
    }
}

struct HueSignaling: Codable, Sendable, Hashable {
    var action: String?
    var signalValues: [String]?

    enum CodingKeys: String, CodingKey {
        case action
        case signalValues = "signal_values"
    }
}

struct HueGradient: Codable, Sendable, Hashable {
    var points: [HueGradientPoint]
    var mode: String?
    var pointsCapable: Int?
    var modeValues: [String]?
    var pixelCount: Int?

    enum CodingKeys: String, CodingKey {
        case points, mode
        case pointsCapable = "points_capable"
        case modeValues = "mode_values"
        case pixelCount = "pixel_count"
    }
}

struct HueGradientPoint: Codable, Sendable, Hashable {
    var color: HueGradientColor
}

struct HueGradientColor: Codable, Sendable, Hashable {
    var xy: HueCIEXY
}

struct HueEffects: Codable, Sendable, Hashable {
    var effect: String?
    var statusValues: [String]?
    var status: String?
    var effectValues: [String]?

    enum CodingKeys: String, CodingKey {
        case effect, status
        case statusValues = "status_values"
        case effectValues = "effect_values"
    }
}

struct HueEffectsV2: Codable, Sendable, Hashable {
    var action: HueEffectAction?
    var status: HueEffectStatus?

    struct HueEffectAction: Codable, Sendable, Hashable {
        var effect: String?
        var parameters: HueEffectParameters?
    }

    struct HueEffectStatus: Codable, Sendable, Hashable {
        var active: String?
        var effectValues: [String]?

        enum CodingKeys: String, CodingKey {
            case active
            case effectValues = "effect_values"
        }
    }

    struct HueEffectParameters: Codable, Sendable, Hashable {
        var speed: Double?
        var colorTemperature: HueColorTemperature?

        enum CodingKeys: String, CodingKey {
            case speed
            case colorTemperature = "color_temperature"
        }
    }
}

struct HueIdentify: Codable, Sendable, Hashable {
    var action: String?
}

struct HuePowerup: Codable, Sendable, Hashable {
    var preset: String?
    var configured: Bool?
    var on: HuePowerupOn?
    var dimming: HuePowerupDimming?
    var color: HuePowerupColor?

    struct HuePowerupOn: Codable, Sendable, Hashable {
        var mode: String?
        var on: HueOnState?
    }

    struct HuePowerupDimming: Codable, Sendable, Hashable {
        var mode: String?
        var dimming: HueDimming?
        var colorTemperature: HueColorTemperature?

        enum CodingKeys: String, CodingKey {
            case mode, dimming
            case colorTemperature = "color_temperature"
        }
    }

    struct HuePowerupColor: Codable, Sendable, Hashable {
        var mode: String?
        var colorTemperature: HueColorTemperature?
        var color: HueColor?

        enum CodingKeys: String, CodingKey {
            case mode
            case colorTemperature = "color_temperature"
            case color
        }
    }
}
