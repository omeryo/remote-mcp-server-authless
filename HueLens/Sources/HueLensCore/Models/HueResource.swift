import Foundation

// MARK: - Core envelope

struct HueResource: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let idV1: String?
    let type: HueResourceType
    let owner: HueResourceRef?
    let metadata: HueMetadata?

    enum CodingKeys: String, CodingKey {
        case id, type, owner, metadata
        case idV1 = "id_v1"
    }
}

struct HueResourceRef: Codable, Sendable, Hashable {
    let rid: UUID
    let rtype: HueResourceType
}

struct HueMetadata: Codable, Sendable, Hashable {
    let name: String?
    let archetype: String?
    let image: HueResourceRef?
    let fixedMired: Int?

    enum CodingKeys: String, CodingKey {
        case name, archetype, image
        case fixedMired = "fixed_mired"
    }
}

// MARK: - Resource types

public enum HueResourceType: String, Codable, CaseIterable, Sendable, Hashable {
    case light
    case groupedLight = "grouped_light"
    case room
    case zone
    case bridgeHome = "bridge_home"
    case scene
    case smartScene = "smart_scene"
    case motion
    case temperature
    case lightLevel = "light_level"
    case button
    case bellButton = "bell_button"
    case relativeRotary = "relative_rotary"
    case contact
    case tamper
    case cameraMotion = "camera_motion"
    case groupedMotion = "grouped_motion"
    case groupedLightLevel = "grouped_light_level"
    case device
    case devicePower = "device_power"
    case deviceSoftwareUpdate = "device_software_update"
    case bridge
    case serviceGroup = "service_group"
    case zigbeeConnectivity = "zigbee_connectivity"
    case zgpConnectivity = "zgp_connectivity"
    case wifiConnectivity = "wifi_connectivity"
    case zigbeeDeviceDiscovery = "zigbee_device_discovery"
    case entertainment
    case entertainmentConfiguration = "entertainment_configuration"
    case speaker
    case behaviorScript = "behavior_script"
    case behaviorInstance = "behavior_instance"
    case geofenceClient = "geofence_client"
    case geolocation
    case homekit
    case matter
    case matterFabric = "matter_fabric"
    case unknown

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = HueResourceType(rawValue: raw) ?? .unknown
    }
}

// MARK: - CLIP v2 envelope

struct HueAPIResponse<T: Decodable>: Decodable {
    let data: [T]
    let errors: [HueAPIError]
}

struct HueAPIError: Decodable, Sendable {
    let description: String
}

// MARK: - Resource graph

struct HueResourceGraph: Sendable {
    var lights: [HueLightResource] = []
    var groupedLights: [HueGroupedLightResource] = []
    var rooms: [HueRoomResource] = []
    var zones: [HueZoneResource] = []
    var scenes: [HueSceneResource] = []
    var motionSensors: [HueMotionResource] = []
    var temperatureSensors: [HueTemperatureResource] = []
    var lightLevelSensors: [HueLightLevelResource] = []
    var buttons: [HueButtonResource] = []
    var contacts: [HueContactResource] = []
    var devices: [HueDeviceResource] = []
    var devicePowers: [HueDevicePowerResource] = []
    var zigbeeConnectivities: [HueZigbeeConnectivityResource] = []
    var behaviorInstances: [HueBehaviorInstanceResource] = []
    var unknowns: [HueUnknownResource] = []
}

struct HueUnknownResource: Identifiable, Codable, Sendable {
    let id: UUID
    let type: HueResourceType
    let rawData: Data

    init(id: UUID, type: HueResourceType, rawData: Data) {
        self.id = id
        self.type = type
        self.rawData = rawData
    }
}
