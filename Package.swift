// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DynamicWallpaper",
    platforms: [
        .macOS(.v11)
    ],
    products: [
        .library(
            name: "DynamicWallpaper",
            targets: ["DynamicWallpaper"]
        ),
        .executable(
            name: "dynamic-wallpaper",
            targets: ["DynamicWallpaperCLI"]
        )
    ],
    targets: [
        .target(
            name: "DynamicWallpaper",
            path: "Sources/DynamicWallpaper"
        ),
        .executableTarget(
            name: "DynamicWallpaperCLI",
            dependencies: ["DynamicWallpaper"],
            path: "Sources/DynamicWallpaperCLI"
        ),
        .testTarget(
            name: "DynamicWallpaperTests",
            dependencies: ["DynamicWallpaper"],
            path: "Tests/DynamicWallpaperTests"
        )
    ]
)
