// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "NotchIsland",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "NotchIslandCore",
            targets: ["NotchIslandCore"]
        ),
        .executable(
            name: "NotchIsland",
            targets: ["NotchIsland"]
        )
    ],
    targets: [
        .target(
            name: "NotchIslandCore"
        ),
        .executableTarget(
            name: "NotchIsland",
            dependencies: ["NotchIslandCore"]
        ),
        .testTarget(
            name: "NotchIslandCoreTests",
            dependencies: ["NotchIslandCore"]
        )
    ]
)
