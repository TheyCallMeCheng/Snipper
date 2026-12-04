// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Snipper",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "SnipperCore",
            targets: ["SnipperCore"]
        ),
        .executable(
            name: "Snipper",
            targets: ["SnipperApp"]
        )
    ],
    targets: [
        .target(
            name: "SnipperCore",
            path: "Sources/SnipperCore",
            resources: [
                .process("Resources")
            ]
        ),
        .executableTarget(
            name: "SnipperApp",
            dependencies: ["SnipperCore"],
            path: "Sources/SnipperApp"
        ),
        .executableTarget(
            name: "SnipperCoreTests",
            dependencies: ["SnipperCore"],
            path: "Tests/SnipperCoreTests"
        )
    ]
)
