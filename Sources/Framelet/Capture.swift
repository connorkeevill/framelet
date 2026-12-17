import AppKit
import ImageIO
import Vision

enum CaptureMode: String, CaseIterable {
    case region = "Capture Area"
    case window = "Capture Window"
    case display = "Capture Main Display"

    var arguments: [String] {
        switch self {
        case .region: ["-i", "-s"]
        case .window: ["-i", "-w"]
        case .display: ["-m"]
        }
    }

    var shortcut: String {
        switch self {
        case .region: "1"
        case .window: "2"
        case .display: "3"
        }
    }
}

struct Capture {
    let image: CGImage
    let date = Date()

    var name: String {
        "Framelet \(date.formatted(.iso8601).replacingOccurrences(of: ":", with: "-"))"
    }

    static func take(_ mode: CaptureMode) async throws -> Capture? {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("capture.png")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-x", "-tpng"] + mode.arguments + [file.path]
        let status = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Int32, Error>) in
            process.terminationHandler = { continuation.resume(returning: $0.terminationStatus) }
            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
        guard FileManager.default.fileExists(atPath: file.path) else {
            if mode != .display, status == 0 || status == 1 { return nil }
            throw CaptureError.failed
        }
        guard status == 0, let source = CGImageSourceCreateWithURL(file as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else {
            throw CaptureError.failed
        }
        return Capture(image: image)
    }

    func recognizeText() throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        try VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }
}

enum CaptureError: LocalizedError {
    case failed
    case imageEncoding
    case clipboard

    var errorDescription: String? {
        switch self {
        case .failed: "macOS didn’t return a screenshot. Check Screen Recording permission and try again."
        case .imageEncoding: "Framelet couldn’t create the PNG."
        case .clipboard: "Framelet couldn’t write to the clipboard."
        }
    }
}
