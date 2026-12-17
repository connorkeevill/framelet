import CoreGraphics
import FrameletCore
import Foundation
import ImageIO

@main
enum ImageEditingChecks {
    static func main() throws {
        try exportPreservesDimensionsAndTransparency()
        try markupRendersAtPreviewCoordinates()
        try boxDrawsFromBottomRightToTopLeft()
        print("Passed all 3 image editing checks.")
    }

    static func exportPreservesDimensionsAndTransparency() throws {
        let original = try blankImage(width: 300, height: 200)
        guard let rendered = ImageEditing.render(original, marks: []), let data = ImageEditing.png(rendered),
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let decoded = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw CheckFailure("PNG round-trip failed")
        }
        try check(rendered === original, "Unedited render should reuse the original")
        try check(decoded.width == 300 && decoded.height == 200, "PNG dimensions changed")
        try check(alpha(decoded, x: 50, y: 50) == 0, "PNG lost transparency")
    }

    static func markupRendersAtPreviewCoordinates() throws {
        let image = try blankImage(width: 400, height: 200)
        let mark = Mark(tool: .pen, ink: .white, points: [CGPoint(x: 0.2, y: 0.25), CGPoint(x: 0.8, y: 0.25)])
        guard let rendered = ImageEditing.render(image, marks: [mark]) else { throw CheckFailure("Render failed") }
        try check(alpha(rendered, x: 200, y: 50) > 100, "Markup missing at preview coordinates")
        try check(alpha(rendered, x: 200, y: 150) == 0, "Markup was mirrored vertically")
    }

    static func boxDrawsFromBottomRightToTopLeft() throws {
        let mark = Mark(tool: .box, ink: .coral, points: [CGPoint(x: 0.75, y: 0.75), CGPoint(x: 0.25, y: 0.25)])
        try check(mark.path(in: CGSize(width: 400, height: 200)).boundingBox ==
                  CGRect(x: 100, y: 50, width: 200, height: 100), "Reverse drag produced the wrong box")
    }

    private static func blankImage(width: Int, height: Int) throws -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        guard let image = context?.makeImage() else { throw CheckFailure("Could not create bitmap") }
        return image
    }

    private static func alpha(_ image: CGImage, x: Int, y: Int) -> UInt8 {
        guard let data = image.dataProvider?.data else { return 255 }
        return CFDataGetBytePtr(data)[y * image.bytesPerRow + x * 4 + 3]
    }

    private static func check(_ condition: Bool, _ message: String) throws {
        if !condition { throw CheckFailure(message) }
    }
}

private struct CheckFailure: Error, CustomStringConvertible {
    let description: String

    init(_ description: String) {
        self.description = description
    }
}
