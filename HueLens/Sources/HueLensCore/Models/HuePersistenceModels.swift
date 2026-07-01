import Foundation
import SwiftData

// MARK: - Cached resource (SwiftData)

@Model
final class CachedHueResource {
    @Attribute(.unique) var resourceId: String
    var resourceType: String
    var name: String
    var roomId: String?
    var roomName: String?
    var zoneIds: [String]
    var isReachable: Bool
    var isEnabled: Bool?
    var isOn: Bool?
    var brightness: Double?
    var batteryLevel: Int?
    var batteryState: String?
    var lastSeen: Date?
    var rawJSON: Data
    var updatedAt: Date

    init(
        resourceId: String,
        resourceType: String,
        name: String,
        roomId: String? = nil,
        roomName: String? = nil,
        zoneIds: [String] = [],
        isReachable: Bool = true,
        isEnabled: Bool? = nil,
        isOn: Bool? = nil,
        brightness: Double? = nil,
        batteryLevel: Int? = nil,
        batteryState: String? = nil,
        lastSeen: Date? = nil,
        rawJSON: Data,
        updatedAt: Date = .now
    ) {
        self.resourceId = resourceId
        self.resourceType = resourceType
        self.name = name
        self.roomId = roomId
        self.roomName = roomName
        self.zoneIds = zoneIds
        self.isReachable = isReachable
        self.isEnabled = isEnabled
        self.isOn = isOn
        self.brightness = brightness
        self.batteryLevel = batteryLevel
        self.batteryState = batteryState
        self.lastSeen = lastSeen
        self.rawJSON = rawJSON
        self.updatedAt = updatedAt
    }

    var hueResourceType: HueResourceType {
        HueResourceType(rawValue: resourceType) ?? .unknown
    }

    var uuid: UUID? { UUID(uuidString: resourceId) }
}

// MARK: - User annotation (SwiftData)

@Model
final class HueDeviceAnnotation {
    @Attribute(.unique) var resourceId: String
    var userNote: String
    var isFavorite: Bool
    var lastViewedAt: Date
    var customName: String?

    init(resourceId: String) {
        self.resourceId = resourceId
        self.userNote = ""
        self.isFavorite = false
        self.lastViewedAt = .now
    }
}

// MARK: - Stored bridge credential (non-sensitive metadata only; secrets go to Keychain)

@Model
final class StoredBridge {
    @Attribute(.unique) var bridgeId: String
    var lastKnownIP: String
    var certificatePublicKeyHash: String
    var deviceName: String
    var addedAt: Date
    var isActive: Bool

    init(
        bridgeId: String,
        lastKnownIP: String,
        certificatePublicKeyHash: String,
        deviceName: String,
        addedAt: Date = .now,
        isActive: Bool = false
    ) {
        self.bridgeId = bridgeId
        self.lastKnownIP = lastKnownIP
        self.certificatePublicKeyHash = certificatePublicKeyHash
        self.deviceName = deviceName
        self.addedAt = addedAt
        self.isActive = isActive
    }
}

// MARK: - Schema container factory

enum HueLensSchema {
    static var schema: Schema {
        Schema([
            CachedHueResource.self,
            HueDeviceAnnotation.self,
            StoredBridge.self,
        ])
    }

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let config = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, configurations: config)
    }
}
