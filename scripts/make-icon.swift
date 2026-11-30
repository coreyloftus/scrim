import AppKit

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let s = CGFloat(px)
    let tile = NSRect(x: s * 0.06, y: s * 0.06, width: s * 0.88, height: s * 0.88)
    let tilePath = NSBezierPath(roundedRect: tile, xRadius: s * 0.2, yRadius: s * 0.2)
    NSGraphicsContext.saveGraphicsState()
    tilePath.addClip()

    let bg = NSGradient(colors: [
        NSColor(calibratedRed: 0.95, green: 0.91, blue: 0.82, alpha: 1),
        NSColor(calibratedRed: 0.85, green: 0.78, blue: 0.67, alpha: 1),
    ])!
    bg.draw(in: tile, angle: -90)

    // Subtle woven paper grid lines.
    NSColor(calibratedRed: 0.55, green: 0.48, blue: 0.38, alpha: 0.12).setStroke()
    let step = max(2, s / 16)
    let grid = NSBezierPath()
    grid.lineWidth = max(0.5, s * 0.004)
    var pos = tile.minX
    while pos <= tile.maxX {
        grid.move(to: NSPoint(x: pos, y: tile.minY))
        grid.line(to: NSPoint(x: pos, y: tile.maxY))
        pos += step
    }
    pos = tile.minY
    while pos <= tile.maxY {
        grid.move(to: NSPoint(x: tile.minX, y: pos))
        grid.line(to: NSPoint(x: tile.maxX, y: pos))
        pos += step
    }
    grid.stroke()
    NSGraphicsContext.restoreGraphicsState()

    // Floating translucent dark overlay card centered over the paper tile.
    let card = NSRect(x: s * 0.18, y: s * 0.26, width: s * 0.64, height: s * 0.48)
    let cardShadow = NSShadow()
    cardShadow.shadowColor = NSColor(white: 0, alpha: 0.28)
    cardShadow.shadowOffset = NSSize(width: 0, height: -s * 0.025)
    cardShadow.shadowBlurRadius = s * 0.05
    NSGraphicsContext.saveGraphicsState()
    cardShadow.set()
    NSColor(calibratedRed: 0.12, green: 0.14, blue: 0.18, alpha: 0.88).setFill()
    NSBezierPath(roundedRect: card, xRadius: s * 0.08, yRadius: s * 0.08).fill()
    NSGraphicsContext.restoreGraphicsState()

    NSColor(calibratedWhite: 1.0, alpha: 0.18).setStroke()
    let cardBorder = NSBezierPath(roundedRect: card, xRadius: s * 0.08, yRadius: s * 0.08)
    cardBorder.lineWidth = max(1, s * 0.012)
    cardBorder.stroke()

    // Crisp text lines inside the overlay card.
    let lineWidths: [CGFloat] = [0.68, 0.52, 0.38]
    for (i, frac) in lineWidths.enumerated() {
        let h = s * 0.055
        let w = card.width * frac
        let y = card.maxY - s * 0.135 - CGFloat(i) * s * 0.105
        let x = card.midX - w / 2
        let alpha: CGFloat = i == 0 ? 0.96 : (i == 1 ? 0.78 : 0.55)
        NSColor(calibratedRed: 0.98, green: 0.96, blue: 0.92, alpha: alpha).setFill()
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h),
                     xRadius: h / 2, yRadius: h / 2).fill()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let set = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Scrim.iconset"
let fm = FileManager.default
try? fm.removeItem(atPath: set)
try fm.createDirectory(atPath: set, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try render(base).write(to: URL(fileURLWithPath: "\(set)/icon_\(base)x\(base).png"))
    try render(base * 2).write(to: URL(fileURLWithPath: "\(set)/icon_\(base)x\(base)@2x.png"))
}
