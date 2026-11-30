import Foundation

enum PaperTexture: String, CaseIterable, Identifiable {
    case softGrain, woven, blotter, coldTooth

    var id: String { rawValue }

    var title: String {
        switch self {
        case .softGrain: return "Soft Grain"
        case .woven: return "Woven"
        case .blotter: return "Blotter"
        case .coldTooth: return "Cold Tooth"
        }
    }
}

final class PaperSettings: ObservableObject {
    var onChange: (() -> Void)?
    var onHotKeysChange: (() -> Void)?

    @Published var enabled: Bool = Defaults.enabled { didSet { changed() } }
    @Published var intensity: Double = Defaults.intensity { didSet { changed() } }
    @Published var veil: Double = Defaults.veil { didSet { changed() } }
    @Published var warmth: Double = Defaults.warmth { didSet { changed() } }
    @Published var texture: PaperTexture = Defaults.texture { didSet { changed() } }
    @Published var togglePaperHotKey: HotKeyCombo = .defaultTogglePaper { didSet { hotKeysChanged() } }

    enum Defaults {
        static let enabled = true
        static let intensity: Double = 0.5
        static let veil: Double = 0.3
        static let warmth: Double = 0.35
        static let texture: PaperTexture = .softGrain
    }

    private enum Key {
        static let enabled = "enabled"
        static let intensity = "intensity"
        static let veil = "veil"
        static let warmth = "warmth"
        static let texture = "texture"
        static let toggleHotKeyCode = "paperToggleHotKeyCode"
        static let toggleHotKeyModifiers = "paperToggleHotKeyModifiers"
    }

    private let defaults = UserDefaults.standard
    private var isLoading = true

    init() {
        load()
        isLoading = false
    }

    func resetHotKey() {
        togglePaperHotKey = .defaultTogglePaper
    }

    private func changed() {
        guard !isLoading else { return }
        save()
        onChange?()
    }

    private func hotKeysChanged() {
        guard !isLoading else { return }
        save()
        onHotKeysChange?()
    }

    private func load() {
        let d = defaults
        d.register(defaults: [
            Key.enabled: Defaults.enabled,
            Key.intensity: Defaults.intensity,
            Key.veil: Defaults.veil,
            Key.warmth: Defaults.warmth,
            Key.texture: Defaults.texture.rawValue,
        ])
        enabled = d.bool(forKey: Key.enabled)
        intensity = min(max(d.double(forKey: Key.intensity), 0), 1)
        veil = min(max(d.double(forKey: Key.veil), 0), 1)
        warmth = min(max(d.double(forKey: Key.warmth), 0), 1)
        texture = PaperTexture(rawValue: d.string(forKey: Key.texture) ?? "") ?? Defaults.texture
        if d.object(forKey: Key.toggleHotKeyCode) != nil {
            togglePaperHotKey = HotKeyCombo(keyCode: UInt32(d.integer(forKey: Key.toggleHotKeyCode)),
                                            modifiers: UInt32(d.integer(forKey: Key.toggleHotKeyModifiers)))
        }
    }

    private func save() {
        let d = defaults
        d.set(enabled, forKey: Key.enabled)
        d.set(intensity, forKey: Key.intensity)
        d.set(veil, forKey: Key.veil)
        d.set(warmth, forKey: Key.warmth)
        d.set(texture.rawValue, forKey: Key.texture)
        d.set(Int(togglePaperHotKey.keyCode), forKey: Key.toggleHotKeyCode)
        d.set(Int(togglePaperHotKey.modifiers), forKey: Key.toggleHotKeyModifiers)
    }
}
