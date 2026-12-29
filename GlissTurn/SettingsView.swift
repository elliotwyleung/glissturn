import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Form {
            Section("Gesture") {
                Toggle("Arm helper", isOn: Binding(
                    get: { appState.isArmed },
                    set: { newValue in
                        if newValue { appState.arm() } else { appState.disarm() }
                    }
                ))
                Toggle("Invert swipe direction", isOn: $appState.invertDirection)
                Toggle("Only accept flicks on external display", isOn: $appState.scopeExternalDisplayOnly)
                Toggle("Only when Preview is frontmost", isOn: $appState.requirePreviewFrontmost)
                Toggle("Use Space / Shift-Space instead of ← / →", isOn: $appState.useSpaceFallback)
            }

            Section("Permissions") {
                LabeledContent("Mac Accessibility") {
                    Text(appState.accessibilityTrusted ? "Allowed" : "Not allowed yet")
                        .foregroundStyle(appState.accessibilityTrusted ? Color.secondary : Color.red)
                }
                if !appState.accessibilityTrusted {
                    Button("Allow GlissTurn in Mac Settings…") {
                        appState.requestAccessibility()
                    }
                }
            }

            Section("About") {
                Text("GlissTurn turns horizontal flicks on a pointer-only touch monitor into Preview page turns. Pinch and multi-touch are out of scope for v1.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text("In Preview, use Single Page or Two Pages — not Continuous Scroll.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .onAppear { appState.refreshAccessibilityStatus() }
    }
}
