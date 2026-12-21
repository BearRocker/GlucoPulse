import AppKit

// Leave the two icons and their localized labels to Finder.
let canvas = NSSize(width: 620, height: 360)
let ink = NSColor(srgbRed: 0.10, green: 0.15, blue: 0.19, alpha: 1)
let teal = NSColor(srgbRed: 0.02, green: 0.43, blue: 0.38, alpha: 1)
func label(_ text: String, y: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color
    ]
    let extent = text.size(withAttributes: attributes)
    text.draw(at: NSPoint(x: (canvas.width - extent.width)/2, y: y), withAttributes: attributes)
}
for scale in [1, 2] {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 620 * scale,
        pixelsHigh: 360 * scale, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = canvas
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSColor(srgbRed: 0.95, green: 0.975, blue: 0.975, alpha: 1).setFill()
    NSRect(origin: .zero, size: canvas).fill()
    label("GlucoPulse Link", y: 286, size: 28, weight: .semibold, color: ink)
    let arrow = NSBezierPath()
    arrow.lineWidth = 4
    arrow.lineJoinStyle = .round
    arrow.lineCapStyle = .round
    arrow.move(to: NSPoint(x: 270, y: 196))
    for (x,y) in [(286,196),(296,214),(308,178),(318,196),(350,196),(337,209)] {
        arrow.line(to: NSPoint(x: x, y: y))
    }
    arrow.move(to: NSPoint(x: 350, y: 196))
    arrow.line(to: NSPoint(x: 337, y: 183))
    teal.setStroke()
    arrow.stroke()
    label("Перетащите GlucoPulse Link в «Программы»", y: 59, size: 16, weight: .medium, color: ink)
    label("Drag GlucoPulse Link to Applications", y: 35, size: 15, weight: .regular, color: teal)
    NSGraphicsContext.restoreGraphicsState()
    let filename = scale == 1 ? "install.png" : "install@2x.png"
    let output = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(filename)
    try bitmap.representation(using: .png, properties: [:])!.write(to: output)
}
