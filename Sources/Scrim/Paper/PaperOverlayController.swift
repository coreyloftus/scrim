import AppKit

private final class PaperOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class PaperOverlayView: NSView {
    var veil = NSColor.clear { didSet { needsDisplay = true } }
    var tile: NSImage? { didSet { needsDisplay = true } }
    var grainOpacity: CGFloat = 1 { didSet { needsDisplay = true } }

    override var isOpaque: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        veil.setFill()
        dirtyRect.fill(using: .sourceOver)
        if let tile, let context = NSGraphicsContext.current?.cgContext {
            context.saveGState()
            context.setAlpha(grainOpacity)
            NSColor(patternImage: tile).setFill()
            dirtyRect.fill(using: .sourceOver)
            context.restoreGState()
        }
    }
}

final class PaperOverlayController {
    private var windows: [CGDirectDisplayID: PaperOverlayWindow] = [:]
    private var tileCache: [PaperTexture: CGImage] = [:]
    private let settings: PaperSettings

    // Hide while macOS screencaptureui is active so it does not capture the overlay window.
    private static let screenshotToolID = "com.apple.screencaptureui"
    private static let screenshotToolStartupGrace: TimeInterval = 2
    private static let screenshotToolStaleAfter: TimeInterval = 60
    private var screenshotToolShowing = false
    private var screenshotToolSeen: [pid_t: Date] = [:]

    init(settings: PaperSettings) {
        self.settings = settings
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        screenshotToolShowing = isScreenshotToolShowing()
        Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.pollScreenshotTool() }
    }

    @objc private func screensChanged() { refresh() }

    private func isScreenshotToolShowing() -> Bool {
        let pids = Set(NSRunningApplication.runningApplications(withBundleIdentifier: Self.screenshotToolID).map(\.processIdentifier))
        screenshotToolSeen = screenshotToolSeen.filter { pids.contains($0.key) }
        for pid in pids where screenshotToolSeen[pid] == nil { screenshotToolSeen[pid] = Date() }
        let live = pids.filter { -(screenshotToolSeen[$0]?.timeIntervalSinceNow ?? 0) < Self.screenshotToolStaleAfter }
        guard !live.isEmpty else { return false }
        if screenshotToolSeen.values.contains(where: { -$0.timeIntervalSinceNow < Self.screenshotToolStartupGrace }) { return true }
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return windows.contains { live.contains(($0[kCGWindowOwnerPID as String] as? pid_t) ?? 0) }
    }

    private func pollScreenshotTool() {
        let showing = isScreenshotToolShowing()
        guard showing != screenshotToolShowing else { return }
        screenshotToolShowing = showing
        refresh()
    }

    func refresh() {
        guard settings.enabled, !screenshotToolShowing else {
            windows.values.forEach { $0.orderOut(nil) }
            return
        }
        let screens = NSScreen.screens
        let live = Set(screens.compactMap(Self.displayID))
        for id in windows.keys where !live.contains(id) {
            windows[id]?.orderOut(nil)
            windows[id] = nil
        }
        for screen in screens {
            guard let id = Self.displayID(screen) else { continue }
            let window = windows[id] ?? makeWindow()
            windows[id] = window
            window.setFrame(screen.frame, display: false)
            apply(to: window, scale: screen.backingScaleFactor)
            window.orderFrontRegardless()
        }
    }

    private func makeWindow() -> PaperOverlayWindow {
        let window = PaperOverlayWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.contentView = PaperOverlayView()
        return window
    }

    private func apply(to window: PaperOverlayWindow, scale: CGFloat) {
        guard let view = window.contentView as? PaperOverlayView else { return }
        let cg = tileCache[settings.texture] ?? {
            let made = TextureGenerator.tile(for: settings.texture)
            tileCache[settings.texture] = made
            return made
        }()
        // Match one texture pixel to one physical pixel across Retina scales.
        let points = CGFloat(cg.width) / scale
        view.tile = NSImage(cgImage: cg, size: NSSize(width: points, height: points))
        view.veil = Self.veilColor(warmth: settings.warmth, level: settings.veil)
        view.grainOpacity = Self.grainOpacity(forIntensity: settings.intensity)
    }

    // Quadratic curve gives finer control at low grain values (2%...50%).
    static func grainOpacity(forIntensity intensity: Double) -> CGFloat {
        CGFloat(0.02 + 0.48 * intensity * intensity)
    }

    // Mid-tone veil flattens contrast; grey at warmth 0, amber-brown at warmth 1.
    static func veilColor(warmth: Double, level: Double) -> NSColor {
        let w = CGFloat(warmth)
        return NSColor(
            srgbRed: 0.55 + (0.65 - 0.55) * w,
            green: 0.55 + (0.50 - 0.55) * w,
            blue: 0.55 + (0.32 - 0.55) * w,
            alpha: CGFloat(0.5 * level))
    }

    private static func displayID(_ screen: NSScreen) -> CGDirectDisplayID? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}
