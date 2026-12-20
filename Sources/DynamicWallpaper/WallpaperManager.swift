import AppKit
import Foundation

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }
}

public struct WallpaperContext: Equatable {
    public let isDark: Bool
    public let focusStatus: FocusModeStatus

    public init(isDark: Bool, focusStatus: FocusModeStatus) {
        self.isDark = isDark
        self.focusStatus = focusStatus
    }
}

public final class WallpaperManager {
    public static let shared = WallpaperManager()

    private let preferences: WallpaperPreferences
    private let focusProvider: FocusModeProviding

    public init(
        preferences: WallpaperPreferences = WallpaperPreferences(),
        focusProvider: FocusModeProviding = FocusModeProvider()
    ) {
        self.preferences = preferences
        self.focusProvider = focusProvider
    }

    public func currentWallpaperContext() -> WallpaperContext {
        WallpaperContext(
            isDark: currentAppearanceIsDark(),
            focusStatus: focusProvider.currentFocusMode()
        )
    }

    public func currentFocusModeStatus() -> FocusModeStatus {
        focusProvider.currentFocusMode()
    }

    public func setWallpaperForCurrentAppearance() {
        setWallpaper(for: currentWallpaperContext())
    }

    public func setWallpaper(for context: WallpaperContext) {
        let configuration = preferences.configuration(for: context.focusStatus.focusMode)
        let isDarkMode = context.isDark
        print("Current appearance: \(isDarkMode ? "Dark" : "Light")")
        print("Current focus: \(context.focusStatus.description)")

        switch context.focusStatus {
        case .active(let mode):
            print("Resolved wallpaper configuration: \(focusScopeDescription(for: mode))")
        case .inactive, .unavailable:
            print("Resolved wallpaper configuration: default (no focus override)")
        }

        let wallpaperPath = isDarkMode ? configuration.darkWallpaper : configuration.lightWallpaper
        let displayOption = isDarkMode ? configuration.darkOption : configuration.lightOption

        guard let path = wallpaperPath else {
            print("No wallpaper configured for \(isDarkMode ? "dark" : "light") mode")
            return
        }

        guard FileManager.default.fileExists(atPath: path) else {
            print("Wallpaper file not found: \(path)")
            return
        }

        setWallpaper(
            url: URL(fileURLWithPath: path),
            displayOption: displayOption,
            allDesktopsFallback: configuration.allDesktopsFallback
        )
    }

    private func focusScopeDescription(for mode: FocusMode) -> String {
        let configurations = preferences.focusConfigurations()
        if configurations[mode.identifier] != nil {
            return "focus-specific (\(mode.identifier))"
        }
        if let name = mode.name, configurations[name] != nil {
            return "focus-specific (\(name))"
        }
        return "default (no configuration for \(mode.name ?? mode.identifier), using fallback)"
    }

    public func configure(_ update: ConfigurationUpdate) {
        preferences.apply(update)
        let scope = update.focusMode.map { "focus mode '\($0)'" } ?? "default"

        if let lightWallpaper = update.lightWallpaper {
            print("Light wallpaper set to: \(lightWallpaper) [\(scope)]")
        }
        if let darkWallpaper = update.darkWallpaper {
            print("Dark wallpaper set to: \(darkWallpaper) [\(scope)]")
        }
        if let lightOption = update.lightOption {
            print("Light display option set to: \(lightOption.rawValue) [\(scope)]")
        }
        if let darkOption = update.darkOption {
            print("Dark display option set to: \(darkOption.rawValue) [\(scope)]")
        }
        if let allDesktopsFallback = update.allDesktopsFallback {
            print("All-desktops AppleScript fallback: \(allDesktopsFallback ? "enabled" : "disabled")")
        }
    }

    public func printCurrentConfiguration() {
        let focusStatus = currentFocusModeStatus()
        let configuration = preferences.configuration(for: focusStatus.focusMode)
        let defaultConfiguration = preferences.configuration()
        let focusConfigurations = preferences.focusConfigurations()

        print("Current Configuration:")
        print("  Defaults domain: \(WallpaperDefaults.suiteName)")
        print("  Current focus: \(focusStatus.description)")
        print("  Effective light wallpaper: \(configuration.lightWallpaper ?? "not set")")
        print("  Effective dark wallpaper: \(configuration.darkWallpaper ?? "not set")")
        print("  Effective light display option: \(configuration.lightOption.rawValue)")
        print("  Effective dark display option: \(configuration.darkOption.rawValue)")
        print("  Default light wallpaper: \(defaultConfiguration.lightWallpaper ?? "not set")")
        print("  Default dark wallpaper: \(defaultConfiguration.darkWallpaper ?? "not set")")
        print("  Default light display option: \(defaultConfiguration.lightOption.rawValue)")
        print("  Default dark display option: \(defaultConfiguration.darkOption.rawValue)")
        print("  All-desktops AppleScript fallback: \(configuration.allDesktopsFallback ? "enabled" : "disabled")")

        if focusConfigurations.isEmpty {
            print("  Focus-specific configurations: none")
        } else {
            print("  Focus-specific configurations:")
            for name in focusConfigurations.keys.sorted() {
                guard let override = focusConfigurations[name] else { continue }
                print("    \(name):")
                print("      Light wallpaper: \(override.lightWallpaper ?? "inherit default")")
                print("      Dark wallpaper: \(override.darkWallpaper ?? "inherit default")")
                print("      Light display option: \(override.lightOption?.rawValue ?? "inherit default")")
                print("      Dark display option: \(override.darkOption?.rawValue ?? "inherit default")")
            }
        }
    }

    public func cleanupOldTiledWallpapers() {
        let tempDir = NSTemporaryDirectory()
        let fileManager = FileManager.default

        do {
            let tempContents = try fileManager.contentsOfDirectory(atPath: tempDir)
            let oldFiles = tempContents.filter {
                ($0.hasPrefix("tiled_wallpaper_") && $0.hasSuffix(".png")) ||
                    ($0 == "Dynamic Wallpaper.png") ||
                    ($0.hasPrefix("Dynamic Wallpaper - Display") && !$0.contains("Dynamic Wallpaper 1") && !$0.contains("Dynamic Wallpaper 2"))
            }

            for filename in oldFiles {
                let filePath = (tempDir as NSString).appendingPathComponent(filename)
                try? fileManager.removeItem(atPath: filePath)
            }
        } catch {
            // Temp cleanup is best-effort.
        }
    }

    public func currentAppearanceIsDark() -> Bool {
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        let style = CFPreferencesCopyAppValue(
            "AppleInterfaceStyle" as CFString,
            kCFPreferencesAnyApplication
        ) as? String
        return style == "Dark"
    }

    private func setWallpaper(url: URL, displayOption: DisplayOption, allDesktopsFallback: Bool) {
        if displayOption == .tile {
            setWallpaperWithTiling(url: url)
            return
        }

        let workspace = NSWorkspace.shared

        for screen in NSScreen.screens {
            var options: [NSWorkspace.DesktopImageOptionKey: Any] = [
                .imageScaling: displayOption.nsImageScaling.rawValue
            ]

            if displayOption.allowsClipping {
                options[.allowClipping] = true
            }

            do {
                try workspace.setDesktopImageURL(url, for: screen, options: options)
                print("Wallpaper set for screen: \(screen.localizedName) with option: \(displayOption.rawValue)")
            } catch {
                print("Failed to set wallpaper for screen \(screen.localizedName): \(error.localizedDescription)")
            }
        }

        if allDesktopsFallback {
            setWallpaperForAllDesktopsWithAppleScript(url: url)
        }
    }

    private func setWallpaperForAllDesktopsWithAppleScript(url: URL) {
        let escapedPath = url.path.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")

        let script = """
        tell application "System Events"
            set picture of every desktop to "\(escapedPath)"
        end tell
        """

        var error: NSDictionary?
        if let appleScript = NSAppleScript(source: script) {
            appleScript.executeAndReturnError(&error)
        }

        if let error {
            print("Failed to set wallpaper for all desktops via AppleScript: \(error)")
        } else {
            print("Wallpaper set for every desktop via AppleScript")
        }
    }

    private func setWallpaperWithTiling(url: URL) {
        guard let sourceImage = NSImage(contentsOf: url) else {
            print("Failed to load source image for tiling")
            return
        }

        let currentIndex = preferences.nextTiledFilenameIndex()

        for screen in NSScreen.screens {
            guard let tiledImage = createTiledImage(sourceImage, screenSize: screen.frame.size) else {
                print("Failed to create tiled image for screen: \(screen.localizedName)")
                continue
            }

            let tempDir = NSTemporaryDirectory()
            let displayID = screen.displayID ?? 0
            let baseName = "Dynamic Wallpaper \(currentIndex)"
            let filename = displayID == 0 ? "\(baseName).png" : "\(baseName) - Display \(displayID).png"
            let tempPath = (tempDir as NSString).appendingPathComponent(filename)
            let tempURL = URL(fileURLWithPath: tempPath)

            guard savePNGImage(tiledImage, to: tempURL) else {
                print("Failed to save tiled image")
                continue
            }

            do {
                let options: [NSWorkspace.DesktopImageOptionKey: Any] = [
                    .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue,
                    .allowClipping: false
                ]
                try NSWorkspace.shared.setDesktopImageURL(tempURL, for: screen, options: options)
                print("Tiled wallpaper set for screen: \(screen.localizedName)")
            } catch {
                print("Failed to set tiled wallpaper: \(error.localizedDescription)")
            }
        }
    }

    private func createTiledImage(_ sourceImage: NSImage, screenSize: CGSize) -> NSImage? {
        let sourceSize = sourceImage.size
        guard sourceSize.width > 0, sourceSize.height > 0 else { return nil }

        let tilesX = Int(ceil(screenSize.width / sourceSize.width))
        let tilesY = Int(ceil(screenSize.height / sourceSize.height))

        let tiledImage = NSImage(size: screenSize)
        tiledImage.lockFocus()

        guard let context = NSGraphicsContext.current?.cgContext else {
            tiledImage.unlockFocus()
            return nil
        }

        context.interpolationQuality = .none
        context.setShouldAntialias(false)

        for y in 0..<tilesY {
            for x in 0..<tilesX {
                let destRect = NSRect(
                    x: CGFloat(x) * sourceSize.width,
                    y: CGFloat(y) * sourceSize.height,
                    width: sourceSize.width,
                    height: sourceSize.height
                )
                sourceImage.draw(in: destRect)
            }
        }

        tiledImage.unlockFocus()
        return tiledImage
    }

    private func savePNGImage(_ image: NSImage, to url: URL) -> Bool {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return false
        }

        let bitmapRep = NSBitmapImageRep(cgImage: cgImage)
        guard let pngData = bitmapRep.representation(using: .png, properties: [:]) else {
            return false
        }

        do {
            try pngData.write(to: url)
            return true
        } catch {
            print("Failed to write PNG: \(error.localizedDescription)")
            return false
        }
    }
}
