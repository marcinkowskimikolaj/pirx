// Zestaw ikon z jednego obrazka 1024x1024: kształt, margines i cień jak w macOS.
//   swift scripts/ikona.swift obrazek.png folder.iconset
import AppKit
let source = NSImage(contentsOfFile: CommandLine.arguments[1])!
let folder = URL(fileURLWithPath: CommandLine.arguments[2])
try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = CGFloat(size * scale)
        let picture = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(px), pixelsHigh: Int(px), bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: picture)
        NSGraphicsContext.current?.imageInterpolation = .high
        let box = NSRect(x: 0, y: 0, width: px, height: px).insetBy(dx: px * 100 / 1024, dy: px * 100 / 1024)
        let shape = NSBezierPath(roundedRect: box, xRadius: box.width * 0.225, yRadius: box.width * 0.225)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = .black.withAlphaComponent(0.3)
        shadow.shadowBlurRadius = px * 0.02
        shadow.shadowOffset = NSSize(width: 0, height: -px * 0.01)
        shadow.set()
        NSColor.black.setFill()
        shape.fill()
        NSGraphicsContext.restoreGraphicsState()
        shape.addClip()
        source.draw(in: box)
        let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
        try! picture.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
