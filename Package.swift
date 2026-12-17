// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OpenScreenShot",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(name: "OpenScreenShot"),
        .testTarget(name: "OpenScreenShotTests", dependencies: ["OpenScreenShot"])
    ],
    swiftLanguageModes: [.v5]
)
