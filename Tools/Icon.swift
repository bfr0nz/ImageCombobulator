import AppKit

for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let n = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let factor = CGFloat(n) / 1024
        NSGraphicsContext.current!.cgContext.scaleBy(x: factor, y: factor)
        let tile = NSBezierPath(roundedRect: NSRect(x: 92, y: 92, width: 840, height: 840),
                                xRadius: 192, yRadius: 192)
        NSGradient(starting: NSColor(srgbRed: 0.08, green: 0.16, blue: 0.55, alpha: 1),
                   ending: NSColor(srgbRed: 0.11, green: 0.77, blue: 1, alpha: 1))!.draw(in: tile, angle: 65)
        NSColor.white.setFill()
        for _ in 0..<6 {
            let blade = NSBezierPath()
            blade.move(to: CGPoint(x: 222, y: 646))
            blade.line(to: CGPoint(x: 544, y: 646))
            blade.line(to: CGPoint(x: 439, y: 828))
            blade.curve(to: CGPoint(x: 222, y: 646), controlPoint1: CGPoint(x: 340, y: 805),
                        controlPoint2: CGPoint(x: 260, y: 735))
            blade.fill()
            let c = NSGraphicsContext.current!.cgContext
            c.translateBy(x: 512, y: 512)
            c.rotate(by: .pi / 3)
            c.translateBy(x: -512, y: -512)
        }
        let suffix = scale == 1 ? "" : "@2x"
        let path = "build/AppIcon.iconset/icon_\(size)x\(size)\(suffix).png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }
}
