import SwiftUI
import AppIntents
import HueLensUI
import HueLensIntents

@main
struct HueLensMain: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
        }
        .modelContainer(appState.modelContainer)
    }
}

// Makes the intents defined in the HueLensIntents package visible to the
// App Intents metadata extractor at build time.
extension HueLensMain: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] {
        [HueLensIntentsPackage.self]
    }
}

// App Shortcuts must be declared in the app target itself; the intents
// they reference live in the HueLensIntents package.
struct HueLensShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: DisableSensorIntent(),
            phrases: [
                "Disable \(\.$sensor) in \(.applicationName)",
                "Turn off \(\.$sensor) sensor in \(.applicationName)",
                "Stop \(\.$sensor) in \(.applicationName)",
            ],
            shortTitle: "Disable Sensor",
            systemImageName: "sensor.fill"
        )
        AppShortcut(
            intent: EnableSensorIntent(),
            phrases: [
                "Enable \(\.$sensor) in \(.applicationName)",
                "Turn on \(\.$sensor) sensor in \(.applicationName)",
            ],
            shortTitle: "Enable Sensor",
            systemImageName: "sensor"
        )
        AppShortcut(
            intent: ContextualActivityIntent(),
            phrases: [
                "Movie time in \(.applicationName)",
                "Good night in \(.applicationName)",
                "Work mode in \(.applicationName)",
            ],
            shortTitle: "Activity Mode",
            systemImageName: "theatermasks"
        )
        AppShortcut(
            intent: RecallSceneIntent(),
            phrases: [
                "Activate \(\.$scene) in \(.applicationName)",
                "Set \(\.$scene) scene in \(.applicationName)",
            ],
            shortTitle: "Scene",
            systemImageName: "theatermasks.fill"
        )
    }
}
