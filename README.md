# GlissTurn

GlissTurn is a Mac menu-bar helper that turns a horizontal flick on a pointer-only touch monitor into a Preview page turn.

Cheap multi-touch monitors often appear to macOS as a mouse. A swipe then becomes a drag and selects text in Preview. GlissTurn watches pointer motion, classifies a horizontal flick, consumes the drag so Preview does not highlight, and sends ← / → (or Space / Shift-Space).

v1 is a local Mac app you build from source. It is not sandboxed, because the event tap needs Accessibility permission. There is no App Store build and no notarized download.

## Requirements

- A Mac running macOS 14 or later
- An external touch monitor that reports as a pointer
- [Xcode](https://apps.apple.com/app/xcode/id497799835) from the App Store (Command Line Tools alone are not enough)
- Accessibility permission for GlissTurn

GlissTurn needs Accessibility because it watches mouse events and posts page-turn keystrokes. Grant that permission only if you want those actions.

## Install from source

1. Clone this repository:

   ```bash
   git clone https://github.com/elliotwyleung/glissturn.git
   cd glissturn
   ```

2. Open **`GlissTurn.xcodeproj`** in Xcode.
3. Select the **GlissTurn** scheme and **My Mac**.
4. If Xcode asks for a Team, pick your Personal Team, or leave the project on ad-hoc signing (`Sign to Run Locally`). The bundle ID is `com.glissturn.GlissTurn`.
5. Press **Run** (⌘R). A hand icon appears in the menu bar.
6. Click the menu-bar icon → **Allow GlissTurn in Mac Settings…**.
7. In Mac Settings, turn on **GlissTurn** under **Privacy & Security → Accessibility**. If that row is already on and the menu still says **Allow…**, remove **GlissTurn** with **−**, click **+**, and add the app shown by **Show this app in Finder**. Then turn it on.
8. **Quit GlissTurn** from its menu, then open that same app again. A new Xcode rebuild can clear Accessibility for an ad-hoc Debug copy, so skip **⌘R** for this relaunch. The menu should then show **Arm**.
9. Click the menu-bar icon → **Arm**.
10. Open a score PDF in **Preview**, use **Single Page** or **Two Pages**, and make Preview frontmost.
11. Flick horizontally on the **external** monitor. The page should turn.

**Disarm** when you are done so normal dragging works again.

### Signing note

This is a local ad-hoc build. Notarization is not required to run the copy you built on your own Mac. If Gatekeeper complains after you copy the `.app` elsewhere, right-click the app and choose Open once, or keep running it from Xcode.

Ad-hoc signing ties Accessibility to each built copy. After a rebuild, Mac Settings can still show **GlissTurn** on while the new copy is not allowed. Remove the old row, add the app from **Show this app in Finder**, turn it on, quit, and open that same app again.

## Run the tests

In Xcode, choose **Product → Test**, or from a Mac terminal:

```bash
xcodebuild test \
  -project GlissTurn.xcodeproj \
  -scheme GlissTurn \
  -destination 'platform=macOS'
```

The tests cover flick distance, direction, speed, cooldown, invert, display-name scoping, matching a flick to the correct screen, Preview-frontmost refusal, and drag consumption. GitHub Actions runs the same `xcodebuild test` command on macOS.

## Menu and settings

The menu bar is for setup and day-to-day use. App preferences live under **GlissTurn Settings…**.

| Control | Where | Purpose |
| --- | --- | --- |
| **Allow GlissTurn in Mac Settings…** | Menu (setup only) | Opens Mac Privacy → Accessibility; hidden once the app is allowed |
| **Show this app in Finder** | Menu (setup only) | Reveals the running Debug app so you can re-add that exact copy in Accessibility |
| **Arm / Disarm** | Menu (after allowed) | Master switch — no keystrokes when disarmed |
| **Last: …** | Menu (after a gesture) | Latest page turn or ignore reason |
| **GlissTurn Settings…** | Menu (after allowed) | App preferences |
| **Invert swipe direction** | GlissTurn Settings | On by default: swipe right to left for the next page, like turning a music-book sheet |
| **Only accept flicks on external display** | GlissTurn Settings | Ignore flicks that start on the built-in laptop screen |
| **Only when Preview is frontmost** | GlissTurn Settings | Refuse to send keys unless Preview is the front app |
| **Use Space / Shift-Space instead of ← / →** | GlissTurn Settings | Fallback if arrow keys do not page |
| **Quit** | Menu | Exit the helper |

## Preview tips

- Use **View → Single Page** or **Two Pages**. Both work with ← / → (or Space) page turns.
- Avoid **Continuous Scroll**. The helper sends page-turn keys, which fight continuous scrolling.
- Keep the score window frontmost while practicing, or leave **Only when Preview is frontmost** on.
- If ← / → do nothing, enable **Use Space / Shift-Space** in **GlissTurn Settings…** and retry.

## How it works

1. With Accessibility granted and **Armed**, a `CGEvent` tap watches left-mouse down / drag / up.
2. Heuristics (code defaults): mostly horizontal, enough distance (~100 pt), fast enough (~≤350 ms), cooldown (~400 ms).
3. Once a press on the score moves more than a few points, remaining drag events are consumed. On mouse-up, a synthetic mouse-up at the starting point ends the press so Preview does not keep a text selection.
4. On a successful flick, the app posts ← or → (or Space / Shift-Space) via `CGEvent` keyboard posts.

Pinch and multi-touch are out of scope. The OS never sees multiple contacts from a pointer-only panel.

## Manual test checklist

Use this during a short practice session and note failures:

- [ ] Arm → flick left on the monitor → **next** page in Preview (invert is on by default)
- [ ] Flick right → **previous** page
- [ ] Tiny nudge / slow drag → **no** page turn (menu shows ignore reason)
- [ ] Vertical-ish drag → ignored
- [ ] After a turn, immediate second flick within ~0.4 s → cooldown (no spam)
- [ ] Disarm → flick does nothing; normal drag/selection works again
- [ ] With “Only accept flicks on external display” on and two screens: trackpad / laptop-screen drag does not page
- [ ] With “Only when Preview is frontmost” on: flick while another app is front → ignored
- [ ] Accessibility denied → Arm prompts / opens Settings; tap does not install
- [ ] Optional: toggle invert; confirm direction flips
- [ ] Optional: Space fallback if arrow keys fail in your Preview mode

Write down which key pair worked on your machine (←→ vs Space) if you need the fallback later.

## Project layout

```
GlissTurn.xcodeproj/          Open this in Xcode
GlissTurn/
  GlissTurnApp.swift          MenuBarExtra entry
  AppState.swift              Arm, settings, and engine lifecycle
  GestureEngine.swift         CGEvent tap, drag consume, display scope
  FlickClassifier.swift       Flick rules, page-turn policy, display geometry
  PreviewKeySender.swift      ←/→ or Space/Shift-Space
  AccessibilityPermission.swift
  MenuBarView.swift
  SettingsView.swift
  Info.plist                  LSUIElement (menu-bar agent)
  GlissTurn.entitlements      Sandbox off
GlissTurnTests/               Unit tests for flick and page-turn rules
```

Build and run the app on a Mac with Xcode. This repository’s CI job uses a macOS runner.

## Issues

Please use [GitHub Issues](https://github.com/elliotwyleung/glissturn/issues) for:

- Bugs in GlissTurn
- Accessibility or setup problems
- Monitor or Preview quirks

This repository is maintained by one person. Outside code is not merged. There is no promise of custom features, an App Store build, or a notarized download.

## Contact

For bugs, Accessibility or setup problems, and monitor quirks, please open a GitHub Issue.

If you want to reach me directly, you can find me on [LinkedIn](https://www.linkedin.com/in/elliotleung).

## License

GlissTurn is released under the [MIT License](LICENSE).

## Out of scope (v1)

- Pinch-zoom / true multi-touch
- Custom PDF viewer
- App Store / sandboxed distribution
- A notarized download
- Kernel / DriverKit / HID reverse engineering
