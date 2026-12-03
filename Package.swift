// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TouchClip",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "TouchClip", targets: ["TouchClip"]),
        .library(name: "TouchClipCore", targets: ["TouchClipCore"])
    ],
    targets: [
        .target(
            name: "CMultitouchBridge",
            path: "Sources/CMultitouchBridge",
            publicHeadersPath: "include"
        ),
        .target(
            name: "TouchClipCore",
            dependencies: ["CMultitouchBridge"],
            path: "Sources/TouchClipCore"
        ),
        .executableTarget(
            name: "TouchClip",
            dependencies: ["CMultitouchBridge", "TouchClipCore"],
            path: "Sources/TouchClip"
        ),
        .testTarget(
            name: "TouchClipCoreTests",
            dependencies: ["TouchClipCore", "CMultitouchBridge"],
            path: "Tests/TouchClipCoreTests"
        )
    ]
)
