import SwiftUI
import SwiftData
import HueLensCore

struct DeviceDetailView: View {
    let resourceId: String
    @Environment(AppState.self) private var appState
    @Query private var resources: [CachedHueResource]
    @State private var showRawJSON = false
    @State private var saveError: HueLensError?

    private var resource: CachedHueResource? {
        resources.first { $0.resourceId == resourceId }
    }

    var body: some View {
        Group {
            if let resource {
                List {
                    identitySection(resource)
                    stateSection(resource)
                    sensorSection(resource)
                    connectivitySection(resource)
                    powerSection(resource)
                    rawJSONSection(resource)
                }
                .navigationTitle(resource.name)
                .navigationBarTitleDisplayMode(.inline)
            } else {
                ContentUnavailableView("Device Not Found", systemImage: "questionmark.circle")
            }
        }
        .alert("Update Error", isPresented: .init(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
            Button("OK") { saveError = nil }
        } message: {
            if let error = saveError { Text(error.localizedDescription) }
        }
    }

    // MARK: - Identity section

    private func identitySection(_ resource: CachedHueResource) -> some View {
        Section("Identity") {
            LabeledContent("Resource ID") {
                Text(resource.resourceId)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            LabeledContent("Type", value: resource.resourceType.replacingOccurrences(of: "_", with: " ").capitalized)
            if let room = resource.roomName {
                LabeledContent("Room", value: room)
            }
        }
    }

    // MARK: - State section (lights)

    @ViewBuilder
    private func stateSection(_ resource: CachedHueResource) -> some View {
        let type_ = resource.hueResourceType
        if type_ == .light || type_ == .groupedLight {
            Section("State") {
                if let isOn = resource.isOn {
                    Toggle("Power", isOn: Binding(
                        get: { isOn },
                        set: { newValue in Task { await setOn(resource, on: newValue) } }
                    ))
                }
                if let brightness = resource.brightness {
                    VStack(alignment: .leading, spacing: 4) {
                        LabeledContent("Brightness", value: "\(Int(brightness))%")
                        Slider(
                            value: Binding(
                                get: { brightness },
                                set: { newValue in
                                    guard let executor = appState.executor else { return }
                                    executor.debouncedPut(
                                        "/resource/light/\(resource.resourceId)",
                                        body: ["dimming": ["brightness": newValue]]
                                    )
                                }
                            ),
                            in: 1...100
                        )
                    }
                }
            }
        }
    }

    // MARK: - Sensor section

    @ViewBuilder
    private func sensorSection(_ resource: CachedHueResource) -> some View {
        let sensorTypes: [HueResourceType] = [.motion, .temperature, .lightLevel, .contact, .button]
        if sensorTypes.contains(resource.hueResourceType) {
            Section("Sensor") {
                if resource.hueResourceType == .motion || resource.hueResourceType == .lightLevel || resource.hueResourceType == .contact {
                    if let enabled = resource.isEnabled {
                        Toggle("Enabled", isOn: Binding(
                            get: { enabled },
                            set: { newValue in Task { await setSensorEnabled(resource, enabled: newValue) } }
                        ))
                    }
                }

                // Parsed sensor state from raw JSON
                if let state = parsedSensorState(resource) {
                    Text(state)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Connectivity section

    @ViewBuilder
    private func connectivitySection(_ resource: CachedHueResource) -> some View {
        if let raw = (try? JSONSerialization.jsonObject(with: resource.rawJSON)) as? [String: Any],
           let connectivity = raw["zigbee_connectivity"] as? [String: Any] {
            Section("Connectivity") {
                if let status = connectivity["status"] as? String {
                    LabeledContent("Status", value: status.replacingOccurrences(of: "_", with: " ").capitalized)
                }
                if let mac = connectivity["mac_address"] as? String {
                    LabeledContent("MAC Address") {
                        Text(mac).font(.caption.monospaced()).textSelection(.enabled)
                    }
                }
            }
        }
    }

    // MARK: - Power section

    @ViewBuilder
    private func powerSection(_ resource: CachedHueResource) -> some View {
        if let battery = resource.batteryLevel {
            Section("Power") {
                VStack(alignment: .leading, spacing: 6) {
                    LabeledContent("Battery Level", value: "\(battery)%")
                    ProgressView(value: Double(battery) / 100.0)
                        .tint(battery < 20 ? .red : battery < 40 ? .orange : .green)
                }
                if let state = resource.batteryState {
                    LabeledContent("Battery State", value: state.capitalized)
                }
            }
        }
    }

    // MARK: - Raw JSON section

    private func rawJSONSection(_ resource: CachedHueResource) -> some View {
        Section {
            DisclosureGroup("Raw JSON", isExpanded: $showRawJSON) {
                if showRawJSON {
                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(prettyJSON(resource.rawJSON))
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                            .padding(4)
                    }
                }
            }
        }
    }

    // MARK: - Actions

    private func setOn(_ resource: CachedHueResource, on: Bool) async {
        guard let executor = appState.executor else { return }
        let op = HueBridgeOperation.setOn(
            resourceId: resource.resourceId,
            resourceType: resource.hueResourceType,
            on: on
        )
        let cmd = HueLensCommand(intent: .control, targets: [], operations: [op], confidence: 1.0, confirmationPhrase: "")
        do {
            let results = try await executor.execute(cmd)
            if let failure = results.first(where: { !$0.success }) {
                saveError = failure.error as? HueLensError ?? .networkUnavailable
            }
        } catch let e as HueLensError {
            saveError = e
        } catch {
            saveError = .networkUnavailable
        }
    }

    private func setSensorEnabled(_ resource: CachedHueResource, enabled: Bool) async {
        guard let executor = appState.executor else { return }
        let op = HueBridgeOperation.setSensorEnabled(
            sensorId: resource.resourceId,
            sensorType: resource.hueResourceType,
            enabled: enabled
        )
        let cmd = HueLensCommand(
            intent: enabled ? .enableSensor : .disableSensor(duration: nil),
            targets: [],
            operations: [op],
            confidence: 1.0,
            confirmationPhrase: ""
        )
        do {
            let results = try await executor.execute(cmd)
            if let failure = results.first(where: { !$0.success }) {
                saveError = failure.error as? HueLensError ?? .networkUnavailable
            }
        } catch let e as HueLensError {
            saveError = e
        } catch {
            saveError = .networkUnavailable
        }
    }

    // MARK: - Helpers

    private func parsedSensorState(_ resource: CachedHueResource) -> String? {
        guard let raw = (try? JSONSerialization.jsonObject(with: resource.rawJSON)) as? [String: Any] else { return nil }

        switch resource.hueResourceType {
        case .motion:
            if let motion = (raw["motion"] as? [String: Any])?["motion"] as? Bool {
                return motion ? "Motion detected" : "No motion"
            }
        case .temperature:
            if let temp = (raw["temperature"] as? [String: Any])?["temperature"] as? Double {
                return String(format: "%.1f°C", temp / 100.0)
            }
        case .lightLevel:
            if let ll = (raw["light"] as? [String: Any])?["light_level"] as? Int {
                let lux = pow(10.0, (Double(ll) - 1.0) / 10000.0)
                return String(format: "%.0f lux", lux)
            }
        case .contact:
            if let state = ((raw["contact"] as? [String: Any])?["contact_report"] as? [String: Any])?["state"] as? String {
                return state == "contact" ? "Closed" : "Open"
            }
        default:
            break
        }
        return nil
    }

    private func prettyJSON(_ data: Data) -> String {
        guard let obj = try? JSONSerialization.jsonObject(with: data),
              let pretty = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]),
              let str = String(data: pretty, encoding: .utf8)
        else { return String(data: data, encoding: .utf8) ?? "" }
        return str
    }
}

// MARK: - CommandExecutor extension for debounced PUT from detail view

extension CommandExecutor {
    nonisolated func debouncedPut(_ path: String, body: some Encodable & Sendable) {
        Task { await self.debouncedPut(path, body: body) }
    }
}
