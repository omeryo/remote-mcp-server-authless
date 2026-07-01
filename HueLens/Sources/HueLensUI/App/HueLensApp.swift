import SwiftUI
import SwiftData
import HueLensCore

@main
struct HueLensApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
        }
        .modelContainer(appState.modelContainer)
    }
}

// MARK: - App state

@Observable
@MainActor
final class AppState {
    var activeBridge: StoredBridge?
    var client: HueBridgeClient?
    var cache: HueResourceCache?
    var executor: CommandExecutor?
    var intentEngine: IntentEngine?
    var isConnected = false
    var connectionError: HueLensError?
    let modelContainer: ModelContainer

    init() {
        modelContainer = (try? HueLensSchema.makeContainer()) ?? (try! HueLensSchema.makeContainer(inMemory: true))
    }

    func connect(to bridge: StoredBridge, credential: BridgeCredential) async {
        let newClient = HueBridgeClient(bridgeIP: bridge.lastKnownIP, credential: credential)
        let ctx = ModelContext(modelContainer)
        let newCache = HueResourceCache(modelContext: ctx)
        let newExecutor = CommandExecutor(client: newClient)
        let newEngine = IntentEngine(modelContext: ctx)

        self.client = newClient
        self.cache = newCache
        self.executor = newExecutor
        self.intentEngine = newEngine
        self.activeBridge = bridge
        self.isConnected = true
        self.connectionError = nil
    }

    func disconnect() {
        client = nil
        cache = nil
        executor = nil
        intentEngine = nil
        activeBridge = nil
        isConnected = false
    }
}

// MARK: - Root view

struct RootView: View {
    @Environment(AppState.self) private var appState
    @Query private var bridges: [StoredBridge]

    var body: some View {
        if appState.isConnected {
            DeviceListView()
        } else if bridges.isEmpty {
            BridgeSetupView()
        } else {
            BridgeSelectionView()
        }
    }
}

struct BridgeSelectionView: View {
    @Environment(AppState.self) private var appState
    @Query private var bridges: [StoredBridge]
    @State private var isConnecting = false
    @State private var error: HueLensError?

    var body: some View {
        NavigationStack {
            List(bridges, id: \.bridgeId) { bridge in
                Button {
                    Task { await connect(to: bridge) }
                } label: {
                    VStack(alignment: .leading) {
                        Text(bridge.deviceName)
                            .font(.headline)
                        Text(bridge.lastKnownIP)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(isConnecting)
            }
            .navigationTitle("Select Bridge")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    NavigationLink("Add Bridge") { BridgeSetupView() }
                }
            }
            .overlay {
                if isConnecting { ProgressView("Connecting…") }
            }
            .alert("Connection Error", isPresented: .init(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: {
                if let error { Text(error.localizedDescription) }
            }
        }
        .task {
            if let active = bridges.first(where: { $0.isActive }) {
                await connect(to: active)
            }
        }
    }

    private func connect(to bridge: StoredBridge) async {
        isConnecting = true
        defer { isConnecting = false }
        do {
            let credential = try await KeychainService.shared.loadBridgeCredential(bridgeId: bridge.bridgeId)
            await appState.connect(to: bridge, credential: credential)
        } catch let e as HueLensError {
            error = e
        } catch {
            self.error = .networkUnavailable
        }
    }
}
