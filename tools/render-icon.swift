import AppKit

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("Usage: swift tools/render-icon.swift <output-directory>\n".utf8))
    exit(64)
}

let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let iconSet = output.appendingPathComponent("AppIcon.iconset", isDirectory: true)
try FileManager.default.createDirectory(at: iconSet, withIntermediateDirectories: true)

func render(size: Int) throws -> Data {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0
    )!
    let graphics = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = graphics
    defer { NSGraphicsContext.restoreGraphicsState() }
    let scale = CGFloat(size) / 1024
    graphics.cgContext.scaleBy(x: scale, y: scale)

    let tile = NSBezierPath(roundedRect: NSRect(x: 60, y: 60, width: 904, height: 904), xRadius: 200, yRadius: 200)
    let top = NSColor(srgbRed: 0.98, green: 0.98, blue: 0.97, alpha: 1)
    let bottom = NSColor(srgbRed: 0.87, green: 0.88, blue: 0.86, alpha: 1)
    NSGradient(starting: top, ending: bottom)?.draw(in: tile, angle: -85)

    tile.lineWidth = 6
    NSColor(srgbRed: 0.75, green: 0.77, blue: 0.74, alpha: 1).setStroke()
    tile.stroke()

    let port = NSBezierPath()
    port.move(to: NSPoint(x: 266, y: 702))
    for point in [NSPoint(x: 758, y: 702), NSPoint(x: 758, y: 428), NSPoint(x: 622, y: 428),
                  NSPoint(x: 622, y: 331), NSPoint(x: 402, y: 331), NSPoint(x: 402, y: 428),
                  NSPoint(x: 266, y: 428)] {
        port.line(to: point)
    }
    port.close()
    port.lineJoinStyle = .round
    port.lineWidth = 43
    NSColor(srgbRed: 0.21, green: 0.23, blue: 0.22, alpha: 1).setStroke()
    port.stroke()

    let contacts = NSBezierPath()
    for x in [397, 512, 627] {
        contacts.move(to: NSPoint(x: x, y: 600))
        contacts.line(to: NSPoint(x: x, y: 534))
    }
    contacts.lineWidth = 39
    contacts.lineCapStyle = .round
    NSColor(srgbRed: 0.15, green: 0.52, blue: 0.33, alpha: 1).setStroke()
    contacts.stroke()
    return bitmap.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try render(size: size).write(to: iconSet.appendingPathComponent("icon_\(size)x\(size).png"))
    try render(size: size * 2).write(to: iconSet.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
try render(size: 160).write(to: output.appendingPathComponent("linkrate-icon.png"))
