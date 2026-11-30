import AppKit

private final class OverlayTextView: NSTextView {
    override var mouseDownCanMoveWindow: Bool { true }
}

private final class OverlayScrollView: NSScrollView {
    var scrollingEnabled = true

    override var mouseDownCanMoveWindow: Bool { true }

    override func scrollWheel(with event: NSEvent) {
        if scrollingEnabled {
            super.scrollWheel(with: event)
        } else {
            nextResponder?.scrollWheel(with: event)
        }
    }
}

final class OverlayPanel: NSPanel {
    private let settings: ClipSettings
    private let scrollView = OverlayScrollView()
    private let textView = OverlayTextView(frame: .zero)

    private var leadingConstraint: NSLayoutConstraint!
    private var trailingConstraint: NSLayoutConstraint!
    private var topConstraint: NSLayoutConstraint!
    private var bottomConstraint: NSLayoutConstraint!

    private var currentText: String?
    private var placeholderMessage = "— no text on clipboard —"
    private var isShowingPlaceholder: Bool { currentText?.isEmpty ?? true }

    // True from present() until dismiss(), including while fading.
    private(set) var isShown = false
    private var autoHideWork: DispatchWorkItem?
    private var targetScreen: NSScreen?
    private var wasFillScreen = false
    private static let fillScreenMargin: CGFloat = 40

    init(settings: ClipSettings) {
        self.settings = settings
        let contentRect = NSRect(x: 0, y: 0,
                                 width: settings.overlayWidth,
                                 height: settings.overlayHeight)
        super.init(contentRect: contentRect,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered,
                   defer: false)

        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true

        let content = NSView()
        content.wantsLayer = true
        content.layer?.cornerRadius = 12
        content.layer?.masksToBounds = true
        contentView = content

        textView.isEditable = false
        textView.isSelectable = false
        textView.isRichText = false
        textView.drawsBackground = false
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = true
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.minSize = .zero
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude,
                                  height: CGFloat.greatestFiniteMagnitude)
        textView.autoresizingMask = [.width]

        scrollView.documentView = textView
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        scrollView.verticalScrollElasticity = .none
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(scrollView)

        leadingConstraint = scrollView.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: settings.padding)
        trailingConstraint = scrollView.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -settings.padding)
        topConstraint = scrollView.topAnchor.constraint(equalTo: content.topAnchor, constant: settings.padding)
        bottomConstraint = scrollView.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -settings.padding)
        NSLayoutConstraint.activate([leadingConstraint, trailingConstraint, topConstraint, bottomConstraint])

        apply()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func show(text: String?, placeholder: String = "— no text on clipboard —") {
        currentText = text
        placeholderMessage = placeholder
        present()
    }

    func present() {
        if settings.fillScreen {
            targetScreen = Self.screenUnderMouse ?? screen ?? NSScreen.main
        }
        layoutContent()

        if !isVisible {
            alphaValue = 0
            orderFrontRegardless()
        }
        isShown = true
        animateAlpha(to: 1, completion: nil)
        scheduleAutoHide()
    }

    func dismiss() {
        isShown = false
        autoHideWork?.cancel()
        autoHideWork = nil
        animateAlpha(to: 0) { [weak self] in
            guard let self, !self.isShown else { return }
            self.orderOut(nil)
            self.alphaValue = 1
        }
    }

    private func animateAlpha(to value: CGFloat, completion: (() -> Void)?) {
        let duration = settings.fadeDuration
        guard duration >= 0.01 else {
            alphaValue = value
            completion?()
            return
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = duration
            animator().alphaValue = value
        }, completionHandler: completion)
    }

    private func scheduleAutoHide() {
        autoHideWork?.cancel()
        autoHideWork = nil
        guard settings.autoHideSeconds > 0 else { return }
        let work = DispatchWorkItem { [weak self] in self?.dismiss() }
        autoHideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + settings.autoHideSeconds, execute: work)
    }

    private static var screenUnderMouse: NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
    }

    func apply() {
        let content = contentView!

        let opacity = min(max(settings.backgroundOpacity, 0), 1)
        content.layer?.backgroundColor = settings.effectiveBackgroundColor.withAlphaComponent(opacity).cgColor

        leadingConstraint.constant = settings.padding
        trailingConstraint.constant = -settings.padding
        topConstraint.constant = settings.padding
        bottomConstraint.constant = -settings.padding

        scrollView.scrollingEnabled = settings.scrollOverflow
        scrollView.hasVerticalScroller = settings.scrollOverflow

        if settings.fillScreen && targetScreen == nil {
            targetScreen = screen ?? NSScreen.main
        }
        layoutContent()

        if wasFillScreen && !settings.fillScreen {
            targetScreen = nil
            restorePosition()
        }
        wasFillScreen = settings.fillScreen
    }

    private func layoutContent() {
        let pad = max(0, settings.padding)
        let fillScreen = settings.fillScreen ? (targetScreen ?? screen ?? NSScreen.main) : nil
        let fillSize = fillScreen.map {
            NSSize(width: $0.visibleFrame.width - 2 * Self.fillScreenMargin,
                   height: $0.visibleFrame.height - 2 * Self.fillScreenMargin)
        }
        let maxSettingW = fillSize.map { Double($0.width) } ?? settings.overlayWidth
        let maxSettingH = fillSize.map { Double($0.height) } ?? settings.overlayHeight
        let minW = min(settings.minOverlayWidth, maxSettingW)
        let minH = min(settings.minOverlayHeight, maxSettingH)
        let maxW = max(maxSettingW, minW)
        let maxH = max(maxSettingH, minH)
        let availableWidth = max(50, maxW - 2 * pad)
        let availableHeight = max(30, maxH - 2 * pad)

        let minFont = max(1, min(settings.minFontSize, settings.maxFontSize))
        let maxFont = settings.autoSizeOverlay && fillScreen == nil
            ? max(minFont, settings.fontSize)
            : max(minFont, settings.maxFontSize)

        let unbreakable = Self.longestUnbreakableRun(in: displayString)
        // Wrapped height scales roughly with size^2, hence sqrt on heightRatio.
        func overflow(_ size: CGFloat) -> CGFloat {
            let widthRatio = unbreakableWidth(unbreakable, fontSize: size) / availableWidth
            let heightRatio = measuredHeight(fontSize: size, width: availableWidth) / availableHeight
            return max(widthRatio, heightRatio.squareRoot())
        }

        var fontSize = settings.fontSize
        if settings.shrinkTextToFit || fillScreen != nil {
            var best = minFont
            var found = false
            var size = maxFont
            for _ in 0..<6 {
                let ratio = overflow(size)
                if ratio <= 1 {
                    best = max(best, size); found = true
                    if size >= maxFont || ratio > 0.98 { break }
                }
                let next = min(maxFont, max(minFont, size / ratio * 0.99))
                if abs(next - size) < 0.25 || (found && next <= best) { break }
                size = next
            }
            fontSize = best
        }

        let attributed = attributedText(fontSize: fontSize)
        var textSize = Self.measure(attributed, width: availableWidth)

        var panelWidth = maxW
        var panelHeight = maxH
        if settings.autoSizeOverlay {
            panelWidth = min(maxW, max(minW, textSize.width + 2 * pad))
            textSize = Self.measure(attributed, width: max(50, panelWidth - 2 * pad))
            panelHeight = min(maxH, max(minH, textSize.height + 2 * pad))
        }

        let visibleHeight = panelHeight - 2 * pad
        let centeringInset = max(0, (visibleHeight - textSize.height) / 2)
        textView.textContainerInset = NSSize(width: 0, height: centeringInset)

        textView.textStorage?.setAttributedString(attributed)
        if let fillScreen {
            let visible = fillScreen.visibleFrame
            setFrame(NSRect(x: visible.midX - panelWidth / 2,
                            y: visible.midY - panelHeight / 2,
                            width: panelWidth,
                            height: panelHeight),
                     display: true)
        } else {
            setFrameKeepingCenter(NSSize(width: panelWidth, height: panelHeight))
        }
        textView.scroll(.zero)
    }

    private var displayString: String {
        isShowingPlaceholder ? placeholderMessage : currentText!
    }

    private func attributedText(fontSize: CGFloat) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = settings.alignment.nsAlignment
        paragraph.lineBreakMode = .byWordWrapping
        let color = isShowingPlaceholder
            ? settings.effectiveTextColor.withAlphaComponent(0.5)
            : settings.effectiveTextColor
        var attributes: [NSAttributedString.Key: Any] = [
            .font: resolvedFont(size: fontSize),
            .foregroundColor: color,
            .paragraphStyle: paragraph,
        ]
        if settings.textShadow {
            let blur = max(0, settings.textShadowBlur)
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.6)
            shadow.shadowOffset = NSSize(width: blur / 2, height: -blur / 2)
            shadow.shadowBlurRadius = blur
            attributes[.shadow] = shadow
        }
        return NSAttributedString(string: displayString, attributes: attributes)
    }

    private func measuredHeight(fontSize: CGFloat, width: CGFloat) -> CGFloat {
        Self.measure(attributedText(fontSize: fontSize), width: width).height
    }

    private static func longestUnbreakableRun(in text: String) -> String {
        let runs: [Substring] = text.split(whereSeparator: { $0.isWhitespace })
        guard let longest = runs.max(by: { $0.count < $1.count }) else { return "" }
        return String(longest)
    }

    private func unbreakableWidth(_ run: String, fontSize: CGFloat) -> CGFloat {
        guard !run.isEmpty else { return 0 }
        let attributed = NSAttributedString(string: run,
                                            attributes: [.font: resolvedFont(size: fontSize)])
        return Self.measure(attributed, width: .greatestFiniteMagnitude).width
    }

    private static func measure(_ text: NSAttributedString, width: CGFloat) -> CGSize {
        let rect = text.boundingRect(with: NSSize(width: width, height: .greatestFiniteMagnitude),
                                     options: [.usesLineFragmentOrigin, .usesFontLeading])
        return CGSize(width: ceil(rect.width) + 2, height: ceil(rect.height) + 2)
    }

    private func resolvedFont(size: CGFloat) -> NSFont {
        let manager = NSFontManager.shared
        let traits: NSFontTraitMask = settings.bold ? .boldFontMask : []
        // NSFontManager weight 5 is regular and 9 is bold on its 0-15 scale.
        let weight = settings.bold ? 9 : 5
        if let font = manager.font(withFamily: settings.fontFamily,
                                   traits: traits,
                                   weight: weight,
                                   size: size) {
            return font
        }
        return settings.bold
            ? NSFont.boldSystemFont(ofSize: size)
            : NSFont.systemFont(ofSize: size)
    }

    private func setFrameKeepingCenter(_ size: NSSize) {
        guard frame.size != size else { return }
        var origin = NSPoint(x: frame.midX - size.width / 2,
                             y: frame.midY - size.height / 2)
        if let screen = screen ?? NSScreen.main {
            let visible = screen.visibleFrame
            origin.x = min(max(origin.x, visible.minX), max(visible.minX, visible.maxX - size.width))
            origin.y = min(max(origin.y, visible.minY), max(visible.minY, visible.maxY - size.height))
        }
        setFrame(NSRect(origin: origin, size: size), display: true)
    }

    func restorePosition() {
        if let origin = settings.savedOrigin() {
            let restored = NSRect(origin: origin, size: frame.size)
            if NSScreen.screens.contains(where: { $0.visibleFrame.intersects(restored) }) {
                setFrameOrigin(origin)
                return
            }
        }
        centerOnMainScreen()
    }

    func centerOnMainScreen() {
        guard let screen = NSScreen.main else {
            center()
            return
        }
        let visible = screen.visibleFrame
        let origin = NSPoint(x: visible.midX - frame.width / 2,
                             y: visible.midY - frame.height / 2)
        setFrameOrigin(origin)
    }
}
