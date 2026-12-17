import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum MarkTool: String, CaseIterable, Identifiable {
    case arrow = "Arrow"
    case box = "Box"
    case pen = "Pen"

    public var id: Self { self }
}

public enum Ink: String, CaseIterable, Identifiable {
    case coral = "Coral"
    case mint = "Mint"
    case white = "White"
    case black = "Black"

    public var id: Self { self }

    public var color: CGColor {
        switch self {
        case .coral: CGColor(srgbRed: 1, green: 0.26, blue: 0.33, alpha: 1)
        case .mint: CGColor(srgbRed: 0.22, green: 0.95, blue: 0.75, alpha: 1)
        case .white: CGColor(gray: 1, alpha: 1)
        case .black: CGColor(gray: 0, alpha: 1)
        }
    }
}

public struct Mark {
    public let tool: MarkTool
    public let ink: Ink
    public var points: [CGPoint]

    public init(tool: MarkTool, ink: Ink, points: [CGPoint]) {
        self.tool = tool
        self.ink = ink
        self.points = points
    }

    public static func lineWidth(in size: CGSize) -> CGFloat {
        min(size.width, size.height) * 0.009
    }

    public func path(in size: CGSize) -> CGPath {
        let path = CGMutablePath()
        guard let first = points.first, let last = points.last, points.count > 1 else { return path }
        func scaled(_ point: CGPoint) -> CGPoint {
            CGPoint(x: point.x * size.width, y: point.y * size.height)
        }
        let start = scaled(first)
        let end = scaled(last)

        switch tool {
        case .arrow:
            let angle = atan2(end.y - start.y, end.x - start.x)
            let length = min(hypot(end.x - start.x, end.y - start.y) * 0.45, Self.lineWidth(in: size) * 5)
            path.move(to: start)
            path.addLine(to: end)
            for direction in [-0.55, 0.55] {
                path.move(to: end)
                path.addLine(to: CGPoint(
                    x: end.x - cos(angle + direction) * length,
                    y: end.y - sin(angle + direction) * length
                ))
            }
        case .box:
            path.addRect(CGRect(
                x: min(start.x, end.x), y: min(start.y, end.y),
                width: abs(end.x - start.x), height: abs(end.y - start.y)
            ))
        case .pen:
            path.move(to: start)
            path.addLines(between: points.map(scaled))
        }
        return path
    }
}

public enum ImageEditing {
    public static func render(_ image: CGImage, marks: [Mark]) -> CGImage? {
        guard !marks.isEmpty else { return image }
        let size = CGSize(width: image.width, height: image.height)
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        let colorSpace = image.colorSpace.flatMap { $0.model == .rgb ? $0 : nil } ?? CGColorSpace(name: CGColorSpace.sRGB)!
        guard let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: 0, space: colorSpace, bitmapInfo: bitmapInfo
        ) else { return nil }
        context.draw(image, in: CGRect(origin: .zero, size: size))
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.setLineWidth(Mark.lineWidth(in: size))
        for mark in marks {
            context.setStrokeColor(mark.ink.color)
            context.addPath(mark.path(in: size))
            context.strokePath()
        }
        return context.makeImage()
    }

    public static func png(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
