// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacTidy",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "MacTidy",
            path: "Sources/MacTidy",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
