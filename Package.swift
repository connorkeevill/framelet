// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Framelet",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "FrameletCore"),
        .executableTarget(name: "Framelet", dependencies: ["FrameletCore"]),
        .executableTarget(name: "FrameletChecks", dependencies: ["FrameletCore"], path: "Tests/FrameletChecks")
    ]
)
