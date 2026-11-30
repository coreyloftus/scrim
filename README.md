# Scrim

A lightweight native macOS menu-bar utility that combines two always-on-top screen overlays in one app:

- **Clipboard overlay** — displays your clipboard text in a fully styleable, floating, draggable overlay above all windows, Spaces, and full-screen apps.
- **Paper veil** — lays a subtle, click-through procedural paper texture and contrast-softening veil over every display to cut glare.

Scrim merges two earlier standalone tools, **ClipDisplay** and **PaperScreen**, into a single Swift + AppKit agent app (`LSUIElement`, no Dock icon, ~0% idle CPU) with one menu-bar item, one unified hotkey registry, and automatic first-launch migration of saved settings from both apps.

## Hotkeys

All global hotkeys use Carbon `RegisterEventHotKey` (no Accessibility or Input Monitoring permission required) and can be rebound in **Settings…** (`⌘,`):

| Default | Action |
|---|---|
| `⌥⇧Space` | Read clipboard and show the floating overlay (press again to dismiss) |
| `⌘⇧H` | Show or hide the clipboard overlay without re-reading the clipboard |
| `⌃⌥P` | Toggle the paper overlay on or off across all displays |

Click any shortcut in Settings, then press a new combination that includes `⌘`, `⌥`, or `⌃` (`⎋` cancels).

## Features

### Clipboard overlay
- Live-updating typography and layout controls: font family, size, bold, drop shadow, alignment, padding, and min/max dimensions.
- Optional **Follow system light/dark mode** with separate color sets for light and dark appearance.
- **Fill the active screen**, **Auto-size overlay to content**, intelligent font fitting (including keeping long unbroken tokens on one line), overflow scrolling, fade duration, and auto-hide delay.
- Drag the overlay anywhere on screen; position and styling persist in `UserDefaults`.

### Paper veil
- One borderless, click-through window per display at `.screenSaver` level, automatically tracking display changes and hiding while the macOS screenshot tool (`screencaptureui`) is active.
- Quick menu-bar controls plus a dedicated **Paper** tab in Settings: on/off toggle, **Grain**, **Veil**, and **Warmth** sliders, and four procedural seamless textures (**Soft Grain**, **Woven**, **Blotter**, **Cold Tooth**).
- Launch arguments override paper settings for one run:
  ```sh
  open /Applications/Scrim.app --args -enabled YES -intensity 0.5 -veil 0.3 -warmth 0.35 -texture woven
  ```

## Build & install

Requires macOS 14+ (Apple Silicon) and Xcode Command Line Tools (full Xcode is not required).

```sh
./build.sh            # builds release binary and assembles build/Scrim.app (ad-hoc signed)
./install.sh          # builds, installs to /Applications/Scrim.app, and launches
./install.sh --login  # also adds Scrim as a hidden Login Item
```

To regenerate the app icon:

```sh
swift scripts/make-icon.swift Scrim.iconset && iconutil -c icns Scrim.iconset -o Resources/AppIcon.icns && rm -rf Scrim.iconset
```

During development:

```sh
swift run
```
