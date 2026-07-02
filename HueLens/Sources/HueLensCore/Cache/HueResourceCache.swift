import Foundation
import SwiftData

// MARK: - Cache update notification

public enum CacheUpdate: Sendable {
    case fullReload
    case resourceUpdated(id: String, type: HueResourceType)
    case resourceAdded(id: String, type: HueResourceType)
    case resourceDeleted(id: String, type: HueResourceType)
}

// MARK: - Resource cache actor

public actor HueResourceCache {
    private let modelContext: ModelContext
    private var continuations: [UUID: AsyncStream<CacheUpdate>.Continuation] = [:]

    public init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    // MARK: - Bulk load from full graph fetch

    public func ingest(_ data: Data) throws {
        // Accepts either the CLIP v2 envelope ({"data": [...], "errors": [...]})
        // or a bare array of resource objects.
        let json = try JSONSerialization.jsonObject(with: data)
        let array: [[String: Any]]
        if let envelope = json as? [String: Any], let inner = envelope["data"] as? [[String: Any]] {
            array = inner
        } else if let direct = json as? [[String: Any]] {
            array = direct
        } else {
            return
        }

        for obj in array {
            guard let typeStr = obj["type"] as? String,
                  let idStr = obj["id"] as? String else { continue }

            let type_ = HueResourceType(rawValue: typeStr) ?? .unknown
            let name = extractName(from: obj)
            let objData = (try? JSONSerialization.data(withJSONObject: obj)) ?? Data()

            let existing = try? modelContext.fetch(
                FetchDescriptor<CachedHueResource>(
                    predicate: #Predicate { $0.resourceId == idStr }
                )
            ).first

            if let existing {
                existing.name = name
                existing.rawJSON = objData
                existing.updatedAt = .now
                applyStateFields(to: existing, from: obj)
            } else {
                let cached = CachedHueResource(
                    resourceId: idStr,
                    resourceType: typeStr,
                    name: name,
                    rawJSON: objData
                )
                applyStateFields(to: cached, from: obj)
                modelContext.insert(cached)
            }
        }

        try modelContext.save()
        broadcast(.fullReload)
    }

    // MARK: - Apply SSE event patch

    public func applyEvent(_ event: HueBridgeEvent) throws {
        switch event {
        case .add(let type_, let id, let data):
            let idStr = id.uuidString.lowercased()
            let existing = try modelContext.fetch(
                FetchDescriptor<CachedHueResource>(
                    predicate: #Predicate { $0.resourceId == idStr }
                )
            ).first

            if existing == nil {
                if let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
                    let name = extractName(from: obj)
                    let cached = CachedHueResource(
                        resourceId: idStr,
                        resourceType: type_.rawValue,
                        name: name,
                        rawJSON: data
                    )
                    applyStateFields(to: cached, from: obj)
                    modelContext.insert(cached)
                    try modelContext.save()
                }
            }
            broadcast(.resourceAdded(id: idStr, type: type_))

        case .update(let type_, let id, let data):
            let idStr = id.uuidString.lowercased()
            if let cached = try modelContext.fetch(
                FetchDescriptor<CachedHueResource>(
                    predicate: #Predicate { $0.resourceId == idStr }
                )
            ).first {
                if let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
                    // Merge patch into existing raw JSON
                    if var existing = (try? JSONSerialization.jsonObject(with: cached.rawJSON)) as? [String: Any] {
                        for (k, v) in obj { existing[k] = v }
                        cached.rawJSON = (try? JSONSerialization.data(withJSONObject: existing)) ?? data
                        applyStateFields(to: cached, from: existing)
                    }
                    cached.updatedAt = .now
                }
                try modelContext.save()
                broadcast(.resourceUpdated(id: idStr, type: type_))
            }

        case .delete(let type_, let id):
            let idStr = id.uuidString.lowercased()
            if let cached = try modelContext.fetch(
                FetchDescriptor<CachedHueResource>(
                    predicate: #Predicate { $0.resourceId == idStr }
                )
            ).first {
                modelContext.delete(cached)
                try modelContext.save()
                broadcast(.resourceDeleted(id: idStr, type: type_))
            }

        case .error(let message):
            print("[HueResourceCache] SSE error: \(message)")
        }
    }

    // MARK: - Updates stream

    public func updates() -> AsyncStream<CacheUpdate> {
        let id = UUID()
        return AsyncStream { continuation in
            self.continuations[id] = continuation
            continuation.onTermination = { _ in
                Task { await self.removeContinuation(id: id) }
            }
        }
    }

    private func removeContinuation(id: UUID) {
        continuations.removeValue(forKey: id)
    }

    private func broadcast(_ update: CacheUpdate) {
        for continuation in continuations.values {
            continuation.yield(update)
        }
    }

    // MARK: - Field extraction helpers

    private func extractName(from obj: [String: Any]) -> String {
        if let meta = obj["metadata"] as? [String: Any], let name = meta["name"] as? String {
            return name
        }
        return obj["id"] as? String ?? "Unknown"
    }

    private func applyStateFields(to cached: CachedHueResource, from obj: [String: Any]) {
        if let on = obj["on"] as? [String: Any] {
            cached.isOn = on["on"] as? Bool
        }
        if let dimming = obj["dimming"] as? [String: Any] {
            cached.brightness = dimming["brightness"] as? Double
        }
        if let enabled = obj["enabled"] as? Bool {
            cached.isEnabled = enabled
        }
        if let power = obj["power_state"] as? [String: Any] {
            cached.batteryLevel = power["battery_level"] as? Int
            cached.batteryState = power["battery_state"] as? String
        }
    }
}
