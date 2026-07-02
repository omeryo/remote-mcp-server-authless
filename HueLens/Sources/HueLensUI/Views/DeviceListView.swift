import SwiftUI
import SwiftData
import HueLensCore

struct DeviceListView: View {
    @Environment(AppState.self) private var appState
    @Query private var resources: [CachedHueResource]
    @State private var filterType: HueResourceType? = nil
    @State private var searchText = ""
    @State private var sortOrder = SortOrder.name
    @State private var sseTask: Task<Void, Never>?

    enum SortOrder: String, CaseIterable, Identifiable {
        case name = "Name"
        case room = "Room"
        case type = "Type"
        case status = "Status"
        case battery = "Battery"
        case updated = "Updated"

        var id: String { rawValue }
    }

    private var filterChips: [(label: String, type: HueResourceType?)] {
        [
            ("All", nil),
            ("Lights", .light),
            ("Sensors", .motion),
            ("Switches", .button),
            ("Scenes", .scene),
            ("Rooms", .room),
            ("Zones", .zone),
            ("Automations", .behaviorInstance),
        ]
    }

    private var filtered: [CachedHueResource] {
        var result = resources

        if let type = filterType {
            let group: [HueResourceType] = type == .motion
                ? [.motion, .temperature, .lightLevel, .contact, .cameraMotion]
                : [type]
            result = result.filter { group.contains($0.hueResourceType) }
        }

        if !searchText.isEmpty {
            result = result.filter {
                $0.name.localizedCaseInsensitiveContains(searchText) ||
                ($0.roomName?.localizedCaseInsensitiveContains(searchText) ?? false) ||
                $0.resourceType.localizedCaseInsensitiveContains(searchText)
            }
        }

        return result.sorted { a, b in
            switch sortOrder {
            case .name: a.name < b.name
            case .room: (a.roomName ?? "") < (b.roomName ?? "")
            case .type: a.resourceType < b.resourceType
            case .status: (a.isReachable ? 0 : 1) < (b.isReachable ? 0 : 1)
            case .battery: (a.batteryLevel ?? 101) < (b.batteryLevel ?? 101)
            case .updated: a.updatedAt > b.updatedAt
            }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                filterBar
                Divider()
                deviceList
            }
            .navigationTitle("HueLens")
            .searchable(text: $searchText, prompt: "Search devices, rooms…")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Picker("Sort", selection: $sortOrder) {
                            ForEach(SortOrder.allCases) { order in
                                Text(order.rawValue).tag(order)
                            }
                        }
                    } label: {
                        Label("Sort", systemImage: "arrow.up.arrow.down")
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        appState.disconnect()
                    } label: {
                        Label("Disconnect", systemImage: "xmark.circle")
                    }
                }
            }
        }
        .task { await startSSE() }
        .onDisappear { sseTask?.cancel() }
    }

    // MARK: - Subviews

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(filterChips, id: \.label) { chip in
                    FilterChip(
                        label: chip.label,
                        isSelected: filterType == chip.type
                    ) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            filterType = chip.type
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    private var deviceList: some View {
        List(filtered, id: \.resourceId) { resource in
            NavigationLink {
                DeviceDetailView(resourceId: resource.resourceId)
            } label: {
                DeviceRow(resource: resource)
            }
            .contextMenu {
                contextMenuItems(for: resource)
            }
        }
        .listStyle(.plain)
        .overlay {
            if filtered.isEmpty && !searchText.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else if resources.isEmpty {
                ContentUnavailableView(
                    "No Devices",
                    systemImage: "lightbulb.slash",
                    description: Text("Loading your Hue devices…")
                )
            }
        }
    }

    @ViewBuilder
    private func contextMenuItems(for resource: CachedHueResource) -> some View {
        switch resource.hueResourceType {
        case .light, .groupedLight:
            Button("Turn On") { Task { await toggle(resource, on: true) } }
            Button("Turn Off", role: .destructive) { Task { await toggle(resource, on: false) } }
            Button("Set to 100%") { Task { await setBrightness(resource, to: 100) } }
            Button("Set to 1%") { Task { await setBrightness(resource, to: 1) } }
        case .motion, .contact, .lightLevel, .temperature:
            Button("Enable Sensor") { Task { await setSensorEnabled(resource, enabled: true) } }
            Button("Disable Sensor", role: .destructive) { Task { await setSensorEnabled(resource, enabled: false) } }
        default:
            EmptyView()
        }
        Divider()
        Button("Copy Device ID") {
            UIPasteboard.general.string = resource.resourceId
        }
    }

    // MARK: - Actions

    private func startSSE() async {
        guard let client = appState.client, let cache = appState.cache else { return }
        sseTask = Task {
            do {
                for try await event in client.eventStream() {
                    guard !Task.isCancelled else { break }
                    try? await cache.applyEvent(event)
                }
            } catch {
                // Stream ended; the client's internal backoff already retried
            }
        }

        // Initial resource graph fetch
        await fetchAllResources()
    }

    private func fetchAllResources() async {
        guard let client = appState.client, let cache = appState.cache else { return }
        do {
            let data = try await client.getRawResourceGraph()
            try await cache.ingest(data)
        } catch {
            // Transient failures are recovered by the SSE reconnect path
        }
    }

    private func toggle(_ resource: CachedHueResource, on: Bool) async {
        guard let executor = appState.executor else { return }
        let op = HueBridgeOperation.setOn(
            resourceId: resource.resourceId,
            resourceType: resource.hueResourceType,
            on: on
        )
        let command = HueLensCommand(intent: .control, targets: [], operations: [op], confidence: 1.0, confirmationPhrase: "")
        _ = try? await executor.execute(command)
    }

    private func setBrightness(_ resource: CachedHueResource, to value: Double) async {
        guard let executor = appState.executor else { return }
        let op = HueBridgeOperation.setBrightness(resourceId: resource.resourceId, brightness: value)
        let command = HueLensCommand(intent: .control, targets: [], operations: [op], confidence: 1.0, confirmationPhrase: "")
        _ = try? await executor.execute(command)
    }

    private func setSensorEnabled(_ resource: CachedHueResource, enabled: Bool) async {
        guard let executor = appState.executor else { return }
        let op = HueBridgeOperation.setSensorEnabled(
            sensorId: resource.resourceId,
            sensorType: resource.hueResourceType,
            enabled: enabled
        )
        let command = HueLensCommand(intent: enabled ? .enableSensor : .disableSensor(duration: nil), targets: [], operations: [op], confidence: 1.0, confirmationPhrase: "")
        _ = try? await executor.execute(command)
    }
}

// MARK: - Device row

struct DeviceRow: View {
    let resource: CachedHueResource

    var body: some View {
        HStack(spacing: 12) {
            // Connectivity indicator
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)

            // Type icon
            Image(systemName: iconName)
                .foregroundStyle(iconColor)
                .frame(width: 28)

            // Name + room
            VStack(alignment: .leading, spacing: 2) {
                Text(resource.name)
                    .font(.body)
                    .lineLimit(1)
                if let room = resource.roomName {
                    Text(room)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            // Trailing summary
            trailingSummary
        }
        .padding(.vertical, 2)
    }

    private var statusColor: Color {
        resource.isReachable ? .green : .red
    }

    private var iconName: String {
        switch resource.hueResourceType {
        case .light: resource.isOn == true ? "lightbulb.fill" : "lightbulb"
        case .groupedLight: "lightbulb.2"
        case .motion: "sensor.fill"
        case .temperature: "thermometer"
        case .lightLevel: "sun.max"
        case .contact: "door.left.hand.open"
        case .button, .bellButton: "hand.tap"
        case .room: "house"
        case .zone: "circle.dashed"
        case .scene: "theatermasks"
        case .behaviorInstance: "clock"
        case .device: "cpu"
        default: "questionmark.circle"
        }
    }

    private var iconColor: Color {
        switch resource.hueResourceType {
        case .light, .groupedLight: resource.isOn == true ? .yellow : .secondary
        case .motion: resource.isEnabled == false ? .red : .blue
        case .temperature: .orange
        case .contact: .green
        default: .secondary
        }
    }

    @ViewBuilder
    private var trailingSummary: some View {
        switch resource.hueResourceType {
        case .light, .groupedLight:
            if let brightness = resource.brightness {
                Text("\(Int(brightness))%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .motion, .contact, .lightLevel, .temperature:
            if resource.isEnabled == false {
                Label("Disabled", systemImage: "pause.circle")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .labelStyle(.iconOnly)
            }
        default:
            if let battery = resource.batteryLevel {
                Label("\(battery)%", systemImage: batteryIcon(battery))
                    .font(.caption)
                    .foregroundStyle(battery < 20 ? .red : .secondary)
            }
        }
    }

    private func batteryIcon(_ level: Int) -> String {
        switch level {
        case 0...10: "battery.0percent"
        case 11...35: "battery.25percent"
        case 36...65: "battery.50percent"
        case 66...85: "battery.75percent"
        default: "battery.100percent"
        }
    }
}

// MARK: - Filter chip

struct FilterChip: View {
    let label: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(isSelected ? Color.accentColor : Color(.systemGray5))
                .foregroundStyle(isSelected ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
