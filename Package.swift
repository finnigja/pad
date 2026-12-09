// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Pad",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Pad",
            path: "Sources/Pad"
        )
    ]
)
