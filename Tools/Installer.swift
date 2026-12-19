import AppKit

// The Finder window places the app and Applications icons over the middle row.
for scale in [1, 2] {
    let width = 660, height = 410
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width * scale,
        pixelsHigh: height * scale, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = NSSize(width: width, height: height)
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let blue = NSColor(srgbRed: 0.07, green: 0.34, blue: 0.78, alpha: 1)
    let ink = NSColor(srgbRed: 0.07, green: 0.15, blue: 0.27, alpha: 1)
    NSGradient(starting: .white, ending: NSColor(srgbRed: 0.88, green: 0.94, blue: 1, alpha: 1))!
        .draw(in: NSRect(origin: .zero, size: bitmap.size), angle: 90)
    func label(_ text: String, _ y: CGFloat, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor) {
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                                    .foregroundColor: color]
        let value = text as NSString
        value.draw(at: NSPoint(x: (660 - value.size(withAttributes: attrs).width)/2, y: y), withAttributes: attrs)
    }
    label("Install ImageCombobulator", 348, 26, .bold, ink)
    label("Drag the app to Applications, then open it from there.", 317, 16, .regular, ink)
    blue.setStroke()
    let arrow = NSBezierPath()
    arrow.lineWidth = 6
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.move(to: NSPoint(x: 285, y: 234))
    arrow.line(to: NSPoint(x: 375, y: 234))
    arrow.move(to: NSPoint(x: 356, y: 253))
    arrow.line(to: NSPoint(x: 375, y: 234))
    arrow.line(to: NSPoint(x: 356, y: 215))
    arrow.stroke()
    blue.withAlphaComponent(0.065).setFill()
    NSBezierPath(roundedRect: NSRect(x: 22, y: 18, width: 616, height: 106), xRadius: 17, yRadius: 17).fill()
    label("First launch", 91, 15, .semibold, blue)
    label("Apple hasn’t notarized this app. If macOS can’t verify the developer,", 68, 14, .regular, ink)
    label("dismiss the alert. If you trust this download, go to System Settings →", 48, 14, .regular, ink)
    label("Privacy & Security → Open Anyway next to ImageCombobulator.", 28, 14, .medium, ink)
    let suffix = scale == 1 ? "" : "@2x"
    try bitmap.representation(using: .png, properties: [:])!.write(to:
        URL(fileURLWithPath: "build/Installer\(suffix).png"))
}
