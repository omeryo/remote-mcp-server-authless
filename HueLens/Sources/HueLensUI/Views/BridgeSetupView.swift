import SwiftUI
import SwiftData
import HueLensCore

struct BridgeSetupView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var phase: SetupPhase = .discovering
    @State private var discovered: [DiscoveredBridge] = []
    @State private var selected: DiscoveredBridge?
    @State private var manualIP = ""
    @State private var showManualEntry = false
    @State private var countdownSeconds = 30
    @State private var isRegistering = false
    @State private var error: Error?

    private let discoveryService = BridgeDiscoveryService()
    private let authService = BridgeAuthService()

    enum SetupPhase {
        case discovering
        case pressButton(DiscoveredBridge)
        case connecting
        case success
    }

    var body: some View {
        NavigationStack {
            Group {
                switch phase {
                case .discovering:
                    discoveringView
                case .pressButton(let bridge):
                    pressButtonView(bridge: bridge)
                case .connecting:
                    connectingView
                case .success:
                    successView
                }
            }
            .navigationTitle("Add Hue Bridge")
            .navigationBarTitleDisplayMode(.inline)
            .alert("Error", isPresented: .init(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("Try Again") {
                    error = nil
                    phase = .discovering
                }
                Button("Cancel", role: .cancel) { dismiss() }
            } message: {
                if let error { Text(error.localizedDescription) }
            }
        }
        .task { await startDiscovery() }
    }

    // MARK: - Discovery phase

    private var discoveringView: some View {
        List {
            Section {
                if discovered.isEmpty {
                    HStack {
                        ProgressView()
                            .padding(.trailing, 8)
                        Text("Searching for Hue Bridges…")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(discovered, id: \.id) { bridge in
                        Button {
                            selected = bridge
                            phase = .pressButton(bridge)
                        } label: {
                            BridgeRow(bridge: bridge)
                        }
                    }
                }
            } header: {
                Text("Found on your network")
            }

            Section {
                if showManualEntry {
                    HStack {
                        TextField("192.168.1.100", text: $manualIP)
                            .keyboardType(.decimalPad)
                            .textContentType(.URL)
                        Button("Connect") { Task { await probeManualIP() } }
                            .disabled(manualIP.isEmpty)
                    }
                } else {
                    Button("Enter IP Address Manually") {
                        withAnimation { showManualEntry = true }
                    }
                }
            } header: {
                Text("Manual")
            }
        }
    }

    // MARK: - Press button phase

    private func pressButtonView(bridge: DiscoveredBridge) -> some View {
        VStack(spacing: 32) {
            Spacer()

            Image(systemName: "dot.radiowaves.left.and.right")
                .font(.system(size: 72))
                .foregroundStyle(.orange)
                .symbolEffect(.pulse)

            VStack(spacing: 12) {
                Text("Press the Button")
                    .font(.title2.bold())
                Text("Press the round link button on the top of your Hue Bridge, then tap Connect.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 32)
            }

            Text(bridgeIP(bridge))
                .font(.caption)
                .foregroundStyle(.tertiary)

            Spacer()

            VStack(spacing: 16) {
                Button(action: { Task { await register(bridge: bridge) } }) {
                    Label("Connect", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(isRegistering)

                Button("Choose Different Bridge") {
                    phase = .discovering
                }
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
    }

    private var connectingView: some View {
        VStack(spacing: 24) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Connecting to Bridge…")
                .foregroundStyle(.secondary)
        }
    }

    private var successView: some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(.green)
            Text("Connected!")
                .font(.title2.bold())
            Text("Your Hue Bridge is now linked to HueLens.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Start Exploring") { dismiss() }
                .buttonStyle(.borderedProminent)
        }
        .padding()
    }

    // MARK: - Actions

    private func startDiscovery() async {
        for await bridges in await discoveryService.discover() {
            discovered = bridges
        }
    }

    private func probeManualIP() async {
        guard !manualIP.isEmpty else { return }
        do {
            let bridge = try await discoveryService.probe(ip: manualIP)
            discovered.append(bridge)
            phase = .pressButton(bridge)
        } catch {
            self.error = error
        }
    }

    private func register(bridge: DiscoveredBridge) async {
        isRegistering = true
        phase = .connecting
        do {
            let deviceName = UIDevice.current.name
            let credential = try await authService.register(bridge: bridge, deviceName: deviceName)
            try await KeychainService.shared.saveBridgeCredential(credential)

            let stored = StoredBridge(
                bridgeId: bridge.id,
                lastKnownIP: bridge.ip,
                certificatePublicKeyHash: credential.certificatePublicKeyHash,
                deviceName: deviceName,
                isActive: true
            )
            modelContext.insert(stored)
            try modelContext.save()

            await appState.connect(to: stored, credential: credential)
            phase = .success
        } catch {
            self.error = error
            phase = .pressButton(bridge)
        }
        isRegistering = false
    }

    private func bridgeIP(_ bridge: DiscoveredBridge) -> String { bridge.ip }
}

struct BridgeRow: View {
    let bridge: DiscoveredBridge

    var body: some View {
        HStack {
            Image(systemName: "network")
                .foregroundStyle(.orange)
                .frame(width: 32)
            VStack(alignment: .leading) {
                Text("Hue Bridge")
                    .font(.headline)
                HStack {
                    Text(bridge.ip)
                    Spacer()
                    Text(bridge.source == .mdns ? "Local Network" : "Philips Cloud")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
