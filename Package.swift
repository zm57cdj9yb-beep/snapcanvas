// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SnapCanvas",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "SnapCanvasCore", targets: ["SnapCanvasCore"]),
        .executable(name: "SnapCanvas", targets: ["SnapCanvas"]),
        .executable(name: "SnapCanvasBench", targets: ["SnapCanvasBench"])
    ],
    targets: [
        .target(
            name: "SnapCanvasCore",
            path: "Sources/SnapCanvasCore",
            linkerSettings: [
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreImage"),
                .linkedFramework("CoreText"),
                .linkedFramework("ImageIO"),
                .linkedFramework("UniformTypeIdentifiers"),
                .linkedFramework("Vision")
            ]
        ),
        .executableTarget(
            name: "SnapCanvas",
            dependencies: ["SnapCanvasCore"],
            path: "Sources/SnapCanvas"
        ),
        .executableTarget(
            name: "SnapCanvasBench",
            dependencies: ["SnapCanvasCore"],
            path: "Sources/SnapCanvasBench"
        ),
        .testTarget(
            name: "SnapCanvasCoreTests",
            dependencies: ["SnapCanvasCore"],
            path: "Tests/SnapCanvasCoreTests"
        )
    ]
)
