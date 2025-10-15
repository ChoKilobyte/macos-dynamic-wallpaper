// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DynamicWallpaper",
    platforms: [
        .macOS(.v11)
    ],
    products: [
        .executable(
            name: "dynamic-wallpaper",
            targets: ["DynamicWallpaper"]
        )
    ],
    targets: [
        .executableTarget(
            name: "DynamicWallpaper",
            path: "Sources"
        )
    ]
)
