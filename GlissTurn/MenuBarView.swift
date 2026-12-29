import AppKit
import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if appState.accessibilityTrusted {
                readyControls
            } else {
                setupControls
            }
        }
        .onAppear {
            appState.refreshAccessibilityStatus()
        }
    }

    /// Not allowed yet: setup CTA, stale-permission recovery, then quit.
    @ViewBuilder
    private var setupControls: some View {
        Button("Allow GlissTurn in Mac Settings…") {
            appState.requestAccessibility()
        }

        Divider()

        Text("If Mac Settings already shows GlissTurn on:")
            .foregroundStyle(.secondary)
        Text("Remove that row, then add this running app.")
            .foregroundStyle(.secondary)
        Button("Show this app in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
        }
        Text("Turn it on, quit, then open the same app again.")
            .foregroundStyle(.secondary)

        Divider()

        Button("Quit GlissTurn") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    /// Allowed: day-to-day controls. No Allow CTA.
    @ViewBuilder
    private var readyControls: some View {
        Button(appState.isArmed ? "Disarm" : "Arm") {
            appState.toggleArmed()
        }
        .keyboardShortcut("a")

        if appState.lastResult != .none {
            Divider()
            Text("Last: \(appState.lastResultDetail)")
                .foregroundStyle(.secondary)
        }

        Divider()

        Button("GlissTurn Settings…") {
            appState.openAppSettings()
        }

        Divider()

        Button("Quit GlissTurn") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
