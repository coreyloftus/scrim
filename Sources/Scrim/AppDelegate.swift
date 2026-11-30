import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let clipSettings: ClipSettings
    private let paperSettings: PaperSettings
    private let hotKeys = HotKeys()
    private var clipOverlay: OverlayPanel!
    private var paperOverlay: PaperOverlayController!

    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private var showClipboardItem: NSMenuItem?
    private var showHideItem: NSMenuItem?
    private var paperToggleItem: NSMenuItem!
    private var textureMenuItem: NSMenuItem!
    private var textureItems: [PaperTexture: NSMenuItem] = [:]
    private var intensitySlider: NSSlider!
    private var veilSlider: NSSlider!
    private var warmthSlider: NSSlider!
    private var intensityLabel: NSTextField!
    private var veilLabel: NSTextField!
    private var warmthLabel: NSTextField!
    private var appearanceObservation: NSKeyValueObservation?

    override init() {
        SettingsMigration.migrateIfNeeded()
        clipSettings = ClipSettings()
        paperSettings = PaperSettings()
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        clipOverlay = OverlayPanel(settings: clipSettings)
        clipOverlay.restorePosition()
        paperOverlay = PaperOverlayController(settings: paperSettings)

        clipSettings.onChange = { [weak self] in
            self?.clipOverlay.apply()
        }
        clipSettings.onResetPosition = { [weak self] in
            guard let self else { return }
            self.clipOverlay.centerOnMainScreen()
            self.clipSettings.saveOrigin(self.clipOverlay.frame.origin)
        }
        clipSettings.onHotKeysChange = { [weak self] in
            self?.registerHotKeys()
        }

        paperSettings.onChange = { [weak self] in
            self?.paperSettingsChanged()
        }
        paperSettings.onHotKeysChange = { [weak self] in
            self?.registerHotKeys()
        }

        // Suspend global hotkeys while a settings recorder is capturing keys.
        NotificationCenter.default.addObserver(forName: .hotKeyRecordingChanged,
                                               object: nil,
                                               queue: .main) { [weak self] note in
            guard let self else { return }
            if note.userInfo?["recording"] as? Bool == true {
                self.hotKeys.unregisterAll()
            } else {
                self.registerHotKeys()
            }
        }

        NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification,
                                               object: clipOverlay,
                                               queue: .main) { [weak self] _ in
            guard let self, !self.clipSettings.fillScreen else { return }
            self.clipSettings.saveOrigin(self.clipOverlay.frame.origin)
        }

        appearanceObservation = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in
            DispatchQueue.main.async { self?.clipOverlay.apply() }
        }

        setUpStatusItem()
        paperSettingsChanged()
        registerHotKeys()
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeys.unregisterAll()
    }

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()

        let clipHeader = NSMenuItem(title: "Clipboard", action: nil, keyEquivalent: "")
        clipHeader.isEnabled = false
        menu.addItem(clipHeader)

        let showClip = NSMenuItem(title: "Show Clipboard",
                                  action: #selector(showClipboard),
                                  keyEquivalent: "")
        showClip.target = self
        menu.addItem(showClip)
        showClipboardItem = showClip

        let showHide = NSMenuItem(title: "Show/Hide Overlay",
                                  action: #selector(toggleClipOverlay),
                                  keyEquivalent: "")
        showHide.target = self
        menu.addItem(showHide)
        showHideItem = showHide

        menu.addItem(.separator())

        let paperHeader = NSMenuItem(title: "Paper", action: nil, keyEquivalent: "")
        paperHeader.isEnabled = false
        menu.addItem(paperHeader)

        paperToggleItem = NSMenuItem(title: "", action: #selector(togglePaperOverlay), keyEquivalent: "")
        paperToggleItem.target = self
        menu.addItem(paperToggleItem)

        intensitySlider = NSSlider(value: paperSettings.intensity, minValue: 0, maxValue: 1,
                                   target: self, action: #selector(intensityChanged(_:)))
        intensityLabel = NSTextField(labelWithString: "")
        menu.addItem(sliderItem(label: intensityLabel, slider: intensitySlider))

        veilSlider = NSSlider(value: paperSettings.veil, minValue: 0, maxValue: 1,
                              target: self, action: #selector(veilChanged(_:)))
        veilLabel = NSTextField(labelWithString: "")
        menu.addItem(sliderItem(label: veilLabel, slider: veilSlider))

        warmthSlider = NSSlider(value: paperSettings.warmth, minValue: 0, maxValue: 1,
                                target: self, action: #selector(warmthChanged(_:)))
        warmthLabel = NSTextField(labelWithString: "")
        menu.addItem(sliderItem(label: warmthLabel, slider: warmthSlider))

        let textureSubmenu = NSMenu()
        for texture in PaperTexture.allCases {
            let item = NSMenuItem(title: texture.title, action: #selector(textureChosen(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = texture.rawValue
            textureItems[texture] = item
            textureSubmenu.addItem(item)
        }
        textureMenuItem = NSMenuItem(title: "Texture", action: nil, keyEquivalent: "")
        textureMenuItem.submenu = textureSubmenu
        menu.addItem(textureMenuItem)

        menu.addItem(.separator())

        let openSettings = NSMenuItem(title: "Settings…",
                                      action: #selector(showSettings),
                                      keyEquivalent: ",")
        openSettings.target = self
        menu.addItem(openSettings)

        let updateItem = NSMenuItem(title: "Check for Update…",
                                    action: #selector(checkForUpdate),
                                    keyEquivalent: "")
        updateItem.target = self
        menu.addItem(updateItem)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit Scrim",
                              action: #selector(NSApplication.terminate(_:)),
                              keyEquivalent: "q")
        menu.addItem(quit)

        statusItem.menu = menu
    }

    private func sliderItem(label: NSTextField, slider: NSSlider) -> NSMenuItem {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 240, height: 44))
        label.font = .menuFont(ofSize: 12)
        label.frame = NSRect(x: 14, y: 24, width: 200, height: 16)
        slider.frame = NSRect(x: 14, y: 4, width: 212, height: 20)
        view.addSubview(label)
        view.addSubview(slider)
        let item = NSMenuItem()
        item.view = view
        return item
    }

    private func paperSettingsChanged() {
        paperOverlay.refresh()
        paperToggleItem.state = paperSettings.enabled ? .on : .off
        paperToggleItem.title = paperSettings.enabled ? "Paper Overlay On" : "Paper Overlay Off"
        textureMenuItem.title = "Texture: \(paperSettings.texture.title)"
        for (texture, item) in textureItems {
            item.state = texture == paperSettings.texture ? .on : .off
        }
        intensitySlider.doubleValue = paperSettings.intensity
        veilSlider.doubleValue = paperSettings.veil
        warmthSlider.doubleValue = paperSettings.warmth
        intensityLabel.stringValue = "Grain  \(Int((paperSettings.intensity * 100).rounded()))%"
        veilLabel.stringValue = "Veil  \(Int((paperSettings.veil * 100).rounded()))%"
        warmthLabel.stringValue = "Warmth  \(Int((paperSettings.warmth * 100).rounded()))%"

        let symbol = paperSettings.enabled ? "square.2.layers.3d.top.filled" : "square.2.layers.3d"
        statusItem.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Scrim")
    }

    private func registerHotKeys() {
        hotKeys.unregisterAll()
        hotKeys.register(clipSettings.showClipboardHotKey) { [weak self] in
            guard let self else { return }
            if self.clipOverlay.isShown {
                self.clipOverlay.dismiss()
            } else {
                self.showClipboard()
            }
        }
        hotKeys.register(clipSettings.toggleOverlayHotKey) { [weak self] in
            self?.toggleClipOverlay()
        }
        hotKeys.register(paperSettings.togglePaperHotKey) { [weak self] in
            self?.togglePaperOverlay()
        }
        updateMenuKeyEquivalents()
    }

    private func updateMenuKeyEquivalents() {
        applyKeyEquivalent(clipSettings.showClipboardHotKey, to: showClipboardItem)
        applyKeyEquivalent(clipSettings.toggleOverlayHotKey, to: showHideItem)
        applyKeyEquivalent(paperSettings.togglePaperHotKey, to: paperToggleItem)
    }

    private func applyKeyEquivalent(_ combo: HotKeyCombo, to item: NSMenuItem?) {
        item?.keyEquivalent = combo.keyEquivalentCharacter ?? ""
        item?.keyEquivalentModifierMask = combo.cocoaModifiers
    }

    @objc private func showClipboard() {
        let pasteboard = NSPasteboard.general
        if let text = pasteboard.string(forType: .string), !text.isEmpty {
            clipOverlay.show(text: text)
        } else if pasteboard.canReadObject(forClasses: [NSImage.self], options: nil) {
            clipOverlay.show(text: nil, placeholder: "— image on clipboard (not supported yet) —")
        } else {
            clipOverlay.show(text: nil)
        }
    }

    @objc private func toggleClipOverlay() {
        if clipOverlay.isShown {
            clipOverlay.dismiss()
        } else {
            clipOverlay.present()
        }
    }

    @objc private func togglePaperOverlay() {
        paperSettings.enabled.toggle()
    }

    @objc private func intensityChanged(_ sender: NSSlider) {
        paperSettings.intensity = sender.doubleValue
    }

    @objc private func veilChanged(_ sender: NSSlider) {
        paperSettings.veil = sender.doubleValue
    }

    @objc private func warmthChanged(_ sender: NSSlider) {
        paperSettings.warmth = sender.doubleValue
    }

    @objc private func textureChosen(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let texture = PaperTexture(rawValue: raw) else { return }
        paperSettings.texture = texture
    }

    @objc private func checkForUpdate() {
        Updater.checkForUpdates()
    }

    @objc private func showSettings() {
        if settingsWindow == nil {
            let hosting = NSHostingController(
                rootView: SettingsView(clipSettings: clipSettings, paperSettings: paperSettings)
            )
            let window = NSWindow(contentViewController: hosting)
            window.title = "Scrim Settings"
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.setContentSize(NSSize(width: 480, height: 620))
            window.contentMinSize = NSSize(width: 460, height: 540)
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
