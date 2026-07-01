import Foundation

// MARK: - Device

struct HueDeviceResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    var metadata: HueDeviceMetadata?
    var productData: HueProductData?
    var usertest: HueUsertest?
    var services: [HueResourceRef]?
    var identify: HueIdentify?

    enum CodingKeys: String, CodingKey {
        case id, metadata, usertest, services, identify
        case idV1 = "id_v1"
        case productData = "product_data"
    }
}

struct HueDeviceMetadata: Codable, Sendable, Hashable {
    var name: String?
    var archetype: String?
    var function: String?
}

struct HueProductData: Codable, Sendable, Hashable {
    var modelId: String?
    var manufacturerName: String?
    var productName: String?
    var productArchetype: String?
    var certified: Bool?
    var softwareVersion: String?
    var hardwarePlatformType: String?

    enum CodingKeys: String, CodingKey {
        case certified
        case modelId = "model_id"
        case manufacturerName = "manufacturer_name"
        case productName = "product_name"
        case productArchetype = "product_archetype"
        case softwareVersion = "software_version"
        case hardwarePlatformType = "hardware_platform_type"
    }
}

struct HueUsertest: Codable, Sendable, Hashable {
    var status: String?
    var usertest: Bool?
}

// MARK: - Device power

struct HueDevicePowerResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    let owner: HueResourceRef?
    var powerState: HuePowerState?

    enum CodingKeys: String, CodingKey {
        case id, owner
        case idV1 = "id_v1"
        case powerState = "power_state"
    }
}

struct HuePowerState: Codable, Sendable, Hashable {
    var batteryLevel: Int?
    var batteryState: HueBatteryState?

    enum CodingKeys: String, CodingKey {
        case batteryLevel = "battery_level"
        case batteryState = "battery_state"
    }
}

enum HueBatteryState: String, Codable, Sendable, Hashable {
    case normal
    case low
    case critical
    case empty

    var displayName: String {
        switch self {
        case .normal: "Normal"
        case .low: "Low"
        case .critical: "Critical"
        case .empty: "Empty"
        }
    }

    var isLow: Bool { self == .low || self == .critical || self == .empty }
}

// MARK: - Device software update

struct HueDeviceSoftwareUpdateResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    let owner: HueResourceRef?
    var state: String?
    var progress: Double?
    var version: HueSoftwareVersion?
    var autoInstall: HueAutoInstall?

    enum CodingKeys: String, CodingKey {
        case id, owner, state, progress, version
        case idV1 = "id_v1"
        case autoInstall = "auto_install"
    }
}

struct HueSoftwareVersion: Codable, Sendable, Hashable {
    var state: String?
    var lastInstall: String?

    enum CodingKeys: String, CodingKey {
        case state
        case lastInstall = "last_install"
    }
}

struct HueAutoInstall: Codable, Sendable, Hashable {
    var on: Bool?
    var on2: Bool?
}

// MARK: - Zigbee connectivity

struct HueZigbeeConnectivityResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    let owner: HueResourceRef?
    var status: HueConnectivityStatus?
    var macAddress: String?
    var extendedPanId: String?

    enum CodingKeys: String, CodingKey {
        case id, owner, status
        case idV1 = "id_v1"
        case macAddress = "mac_address"
        case extendedPanId = "extended_pan_id"
    }
}

enum HueConnectivityStatus: String, Codable, Sendable, Hashable {
    case connected
    case disconnected
    case connectivityIssue = "connectivity_issue"
    case unidirectionalIncoming = "unidirectional_incoming"

    var displayName: String {
        switch self {
        case .connected: "Connected"
        case .disconnected: "Disconnected"
        case .connectivityIssue: "Connectivity Issue"
        case .unidirectionalIncoming: "Unidirectional"
        }
    }

    var isConnected: Bool { self == .connected }
}

// MARK: - Behavior instance (automations)

struct HueBehaviorInstanceResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    var metadata: HueBehaviorMetadata?
    var enabled: Bool?
    var scriptId: String?
    var configuration: [String: AnyCodable]?
    var dependees: [HueBehaviorDependee]?
    var status: String?
    var errorCode: String?

    enum CodingKeys: String, CodingKey {
        case id, enabled, metadata, configuration, dependees, status
        case idV1 = "id_v1"
        case scriptId = "script_id"
        case errorCode = "error_code"
    }
}

struct HueBehaviorMetadata: Codable, Sendable, Hashable {
    var name: String?
}

struct HueBehaviorDependee: Codable, Sendable, Hashable {
    var type: HueResourceType?
    var target: HueResourceRef?
    var level: String?
}

// AnyCodable for arbitrary JSON
struct AnyCodable: Codable, Sendable, Hashable {
    let value: Any

    static func == (lhs: AnyCodable, rhs: AnyCodable) -> Bool { false }
    func hash(into hasher: inout Hasher) {}

    init(_ value: Any) { self.value = value }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let bool = try? container.decode(Bool.self) {
            value = bool
        } else if let int = try? container.decode(Int.self) {
            value = int
        } else if let double = try? container.decode(Double.self) {
            value = double
        } else if let string = try? container.decode(String.self) {
            value = string
        } else if let array = try? container.decode([AnyCodable].self) {
            value = array.map(\.value)
        } else if let dict = try? container.decode([String: AnyCodable].self) {
            value = dict.mapValues(\.value)
        } else {
            value = NSNull()
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case let bool as Bool: try container.encode(bool)
        case let int as Int: try container.encode(int)
        case let double as Double: try container.encode(double)
        case let string as String: try container.encode(string)
        default: try container.encodeNil()
        }
    }
}

// MARK: - Bridge resource

struct HueBridgeResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    var bridgeId: String?
    var timeZone: HueBridgeTimeZone?

    enum CodingKeys: String, CodingKey {
        case id
        case bridgeId = "bridge_id"
        case timeZone = "time_zone"
    }
}

struct HueBridgeTimeZone: Codable, Sendable, Hashable {
    var timeZone: String?

    enum CodingKeys: String, CodingKey {
        case timeZone = "time_zone"
    }
}
