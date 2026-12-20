import Darwin
import Foundation
import DynamicWallpaper

func writeStandardError(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}

func exitWithError(_ error: CustomStringConvertible) -> Never {
    writeStandardError("Error: \(error.description)")
    writeStandardError("")
    writeStandardError(usageText)
    Darwin.exit(64)
}

let parser = CLIParser()
setvbuf(stdout, nil, _IONBF, 0)

do {
    let command = try parser.parse(CommandLine.arguments)

    switch command {
    case .listen:
        print("Dynamic Wallpaper Listener Started")
        WallpaperManager.shared.cleanupOldTiledWallpapers()
        let listener = ThemeChangeListener()
        listener.startListening()
        RunLoop.main.run()
    case .help:
        print(usageText)
        Darwin.exit(0)
    case .status:
        WallpaperManager.shared.printCurrentConfiguration()
        Darwin.exit(0)
    case .apply:
        WallpaperManager.shared.setWallpaperForCurrentAppearance()
        Darwin.exit(0)
    case .configure(let update):
        try ConfigurationValidator().validate(update)
        WallpaperManager.shared.configure(update)
        Darwin.exit(0)
    }
} catch let error as CLIError {
    exitWithError(error)
} catch let error as ConfigurationValidationError {
    exitWithError(error)
} catch {
    writeStandardError("Unexpected error: \(error.localizedDescription)")
    Darwin.exit(1)
}
