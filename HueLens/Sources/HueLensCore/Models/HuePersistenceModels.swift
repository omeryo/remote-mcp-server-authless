import Foundation
import SwiftData

// MARK: - Cached resource (SwiftData)

@Model
public final class CachedHueResource {
    @Attribute(.unique) public var resourceId: String
    public var resourceType: String
    public var name: String
    public var roomId: String?
    public var roomName: String?
    public var zoneIds: [String]
    public var isReachable: Bool
    public var isEnabled: Bool?
    public var isOn: Bool?
    public var brightness: Double?
    public var batteryLevel: Int?
    public var batteryState: String?
    public var lastSeen: Date?
    public var rawJSON: Data
    public var updatedAt: Date

    public init(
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

    public var hueResourceType: HueResourceType {
        HueResourceType(rawValue: resourceType) ?? .unknown
    }

    public var uuid: UUID? { UUID(uuidString: resourceId) }
}

// MARK: - User annotation (SwiftData)

@Model
public final class HueDeviceAnnotation {
    @Attribute(.unique) public var resourceId: String
    public var userNote: String
    public var isFavorite: Bool
    public var lastViewedAt: Date
    public var customName: String?

    public init(resourceId: String) {
        self.resourceId = resourceId
        self.userNote = ""
        self.isFavorite = false
        self.lastViewedAt = .now
    }
}

// MARK: - Stored bridge credential (non-sensitive metadata only; secrets go to Keychain)

@Model
public final class StoredBridge {
    @Attribute(.unique) public var bridgeId: String
    public var lastKnownIP: String
    public var certificatePublicKeyHash: String
    public var deviceName: String
    public var addedAt: Date
    public var isActive: Bool

    public init(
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

public enum HueLensSchema {
    public static var schema: Schema {
        Schema([
            CachedHueResource.self,
            HueDeviceAnnotation.self,
            StoredBridge.self,
        ])
    }

    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let config = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, configurations: config)
    }
}
