// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Scrim",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "Scrim",
            path: "Sources/Scrim",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
