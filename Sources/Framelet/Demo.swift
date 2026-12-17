import AppKit

@MainActor
func makeDemo() throws -> Capture {
    let size = CGSize(width: 1440, height: 900)
    let image = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )
    guard let image, let context = NSGraphicsContext(bitmapImageRep: image) else { throw CaptureError.imageEncoding }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    defer { NSGraphicsContext.restoreGraphicsState() }

    func text(_ text: String, x: CGFloat, y: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
        (text as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color
        ])
    }

    let background = NSColor(srgbRed: 0.055, green: 0.09, blue: 0.11, alpha: 1)
    let mint = NSColor(srgbRed: 0.49, green: 0.96, blue: 0.78, alpha: 1)
    background.setFill()
    NSBezierPath(rect: CGRect(origin: .zero, size: size)).fill()
    background.blended(withFraction: 0.09, of: mint)?.setFill()
    NSBezierPath(roundedRect: CGRect(x: 100, y: 100, width: 1240, height: 700), xRadius: 44, yRadius: 44).fill()
    text("F R A M E L E T   /   S A M P L E", x: 166, y: 699, size: 25, weight: .semibold, color: mint)
    text("Make your point.", x: 154, y: 455, size: 112, weight: .bold, color: .white)
    text("Try an arrow, box, or pen stroke on this sample image.", x: 166, y: 366, size: 34, weight: .regular, color: mint)
    text("This is a generated image, not a screenshot of your Mac.", x: 166, y: 165, size: 25, weight: .medium, color: .lightGray)

    guard let cgImage = image.cgImage else { throw CaptureError.imageEncoding }
    return Capture(image: cgImage)
}
