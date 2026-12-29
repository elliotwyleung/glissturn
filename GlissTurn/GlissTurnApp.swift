import SwiftUI

@main
struct GlissTurnApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(appState)
        } label: {
            Label(
                appState.isArmed ? "Armed" : "Disarmed",
                systemImage: appState.isArmed ? "hand.point.right.fill" : "hand.raised"
            )
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView()
                .environmentObject(appState)
                .frame(width: 420, height: 360)
        }
    }
}
