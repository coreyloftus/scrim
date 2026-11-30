import Foundation

enum SettingsMigration {
    private static let doneKey = "didMigrateLegacySettings"
    private static let clipDisplayDomain = "com.loftuslogic.clipdisplay"
    private static let paperScreenDomain = "local.cml.paperscreen"

    private static let clipDisplayKeys = [
        "fontFamily", "fontSize", "minFontSize", "maxFontSize", "bold",
        "textColor", "backgroundColor", "followSystemAppearance",
        "lightTextColor", "lightBackgroundColor", "darkTextColor", "darkBackgroundColor",
        "backgroundOpacity", "alignment", "padding",
        "overlayWidth", "overlayHeight", "minOverlayWidth", "minOverlayHeight",
        "autoSizeOverlay", "shrinkTextToFit", "scrollOverflow",
        "textShadow", "textShadowBlur", "fillScreen",
        "fadeDuration", "autoHideSeconds",
        "panelHasOrigin", "panelOriginX", "panelOriginY",
        "showHotKeyCode", "showHotKeyModifiers",
        "toggleHotKeyCode", "toggleHotKeyModifiers",
    ]

    private static let paperScreenKeys = [
        "enabled", "intensity", "veil", "warmth", "texture",
    ]

    // Copies saved keys from the two retired apps once on first launch.
    static func migrateIfNeeded(defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: doneKey) else { return }

        let currentDomain = Bundle.main.bundleIdentifier
            .flatMap { defaults.persistentDomain(forName: $0) } ?? [:]

        copy(keys: clipDisplayKeys, fromDomain: clipDisplayDomain, into: defaults, existing: currentDomain)
        copy(keys: paperScreenKeys, fromDomain: paperScreenDomain, into: defaults, existing: currentDomain)
        defaults.set(true, forKey: doneKey)
    }

    private static func copy(keys: [String],
                             fromDomain domainName: String,
                             into defaults: UserDefaults,
                             existing: [String: Any]) {
        guard let legacy = defaults.persistentDomain(forName: domainName) else { return }
        for key in keys where existing[key] == nil {
            if let value = legacy[key] {
                defaults.set(value, forKey: key)
            }
        }
    }
}
