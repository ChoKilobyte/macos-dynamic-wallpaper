import Foundation
import AppKit

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        return deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }
}

class WallpaperManager {
    static let shared = WallpaperManager()

    // UserDefaults keys
    private let lightWallpaperKey = "LightModeWallpaper"
    private let darkWallpaperKey = "DarkModeWallpaper"
    private let lightDisplayOptionKey = "LightModeDisplayOption"
    private let darkDisplayOptionKey = "DarkModeDisplayOption"
    private let lastFilenameIndexKey = "LastFilenameIndex"

    private let defaults = UserDefaults.standard

    enum DisplayOption: String {
        case tile = "tile"
        case stretch = "stretch"
        case fit = "fit"
        case fill = "fill"
        case center = "center"

        var nsImageScaling: NSImageScaling {
            switch self {
            case .tile:
                return .scaleNone
            case .stretch:
                return .scaleAxesIndependently
            case .fit:
                return .scaleProportionallyUpOrDown
            case .fill:
                return .scaleProportionallyUpOrDown
            case .center:
                return .scaleNone
            }
        }

        var fillsScreen: Bool {
            return self == .fill
        }
    }

    func setWallpaperForCurrentAppearance() {
        let isDarkMode = isDarkModeEnabled()
        print("Current appearance: \(isDarkMode ? "Dark" : "Light")")

        let wallpaperPath: String?
        let displayOption: DisplayOption

        if isDarkMode {
            wallpaperPath = defaults.string(forKey: darkWallpaperKey)
            let optionString = defaults.string(forKey: darkDisplayOptionKey) ?? "fill"
            displayOption = DisplayOption(rawValue: optionString) ?? .fill
        } else {
            wallpaperPath = defaults.string(forKey: lightWallpaperKey)
            let optionString = defaults.string(forKey: lightDisplayOptionKey) ?? "fill"
            displayOption = DisplayOption(rawValue: optionString) ?? .fill
        }

        guard let path = wallpaperPath else {
            print("No wallpaper configured for \(isDarkMode ? "dark" : "light") mode")
            return
        }

        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: path) else {
            print("Wallpaper file not found: \(path)")
            return
        }

        setWallpaper(url: url, displayOption: displayOption)
    }

    private func isDarkModeEnabled() -> Bool {
        let appearance = UserDefaults.standard.string(forKey: "AppleInterfaceStyle")
        return appearance == "Dark"
    }

    private func setWallpaper(url: URL, displayOption: DisplayOption) {
        // Tile mode requires special handling via AppleScript
        if displayOption == .tile {
            setWallpaperWithTiling(url: url)
            return
        }

        // Use NSWorkspace API for other modes
        let workspace = NSWorkspace.shared

        // Get all screens
        for screen in NSScreen.screens {
            var options: [NSWorkspace.DesktopImageOptionKey: Any] = [
                .imageScaling: displayOption.nsImageScaling.rawValue
            ]

            if displayOption.fillsScreen {
                options[.allowClipping] = true
            }

            do {
                try workspace.setDesktopImageURL(url, for: screen, options: options)
                print("Wallpaper set for screen: \(screen.localizedName) with option: \(displayOption.rawValue)")
            } catch {
                print("Failed to set wallpaper for screen \(screen.localizedName): \(error.localizedDescription)")
            }
        }

        // NSWorkspace can miss external displays/spaces on some macOS setups.
        // System Events' "every desktop" applies the picture across all
        // currently known desktops, including desktops on external displays.
        setWallpaperForAllDesktopsWithAppleScript(url: url)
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

        if let error = error {
            print("Failed to set wallpaper for all desktops via AppleScript: \(error)")
        } else {
            print("Wallpaper set for every desktop via AppleScript")
        }
    }

    private func setWallpaperWithTiling(url: URL) {
        // Create a tiled version of the image for each screen
        guard let sourceImage = NSImage(contentsOf: url) else {
            print("Failed to load source image for tiling")
            return
        }

        // Alternate between two filenames to force macOS to reload
        let lastIndex = defaults.integer(forKey: lastFilenameIndexKey)
        let currentIndex = (lastIndex == 1) ? 2 : 1
        defaults.set(currentIndex, forKey: lastFilenameIndexKey)

        for screen in NSScreen.screens {
            guard let tiledImage = createTiledImage(sourceImage, screenSize: screen.frame.size) else {
                print("Failed to create tiled image for screen: \(screen.localizedName)")
                continue
            }

            // Save tiled image to temporary file with alternating name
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

            // Set the tiled image as wallpaper using fill mode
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

        // Calculate how many tiles we need
        let tilesX = Int(ceil(screenSize.width / sourceSize.width))
        let tilesY = Int(ceil(screenSize.height / sourceSize.height))

        let tiledImage = NSImage(size: screenSize)
        tiledImage.lockFocus()

        // Disable antialiasing for sharp tiles
        guard let context = NSGraphicsContext.current?.cgContext else {
            tiledImage.unlockFocus()
            return nil
        }

        context.interpolationQuality = .none
        context.setShouldAntialias(false)

        // Draw tiles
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

    func cleanupOldTiledWallpapers() {
        let tempDir = NSTemporaryDirectory()
        let fileManager = FileManager.default

        do {
            let tempContents = try fileManager.contentsOfDirectory(atPath: tempDir)
            // Clean up old UUID-based filenames and old non-numbered "Dynamic Wallpaper" files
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
            // Silently fail if cleanup doesn't work
        }
    }

    func configureDefaults(lightWallpaper: String?, darkWallpaper: String?,
                          lightOption: String?, darkOption: String?) {
        if let light = lightWallpaper {
            defaults.set(light, forKey: lightWallpaperKey)
            print("Light wallpaper set to: \(light)")
        }
        if let dark = darkWallpaper {
            defaults.set(dark, forKey: darkWallpaperKey)
            print("Dark wallpaper set to: \(dark)")
        }
        if let lightOpt = lightOption {
            defaults.set(lightOpt, forKey: lightDisplayOptionKey)
            print("Light display option set to: \(lightOpt)")
        }
        if let darkOpt = darkOption {
            defaults.set(darkOpt, forKey: darkDisplayOptionKey)
            print("Dark display option set to: \(darkOpt)")
        }
    }

    func printCurrentConfiguration() {
        print("Current Configuration:")
        print("  Light wallpaper: \(defaults.string(forKey: lightWallpaperKey) ?? "not set")")
        print("  Dark wallpaper: \(defaults.string(forKey: darkWallpaperKey) ?? "not set")")
        print("  Light display option: \(defaults.string(forKey: lightDisplayOptionKey) ?? "fill")")
        print("  Dark display option: \(defaults.string(forKey: darkDisplayOptionKey) ?? "fill")")
    }
}

class ThemeChangeListener {
    func startListening() {
        print("Starting to listen for theme changes...")

        // Listen for appearance changes
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleThemeChange),
            name: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil
        )

        // Set initial wallpaper
        WallpaperManager.shared.setWallpaperForCurrentAppearance()
    }

    @objc func handleThemeChange() {
        print("Theme changed notification received")
        WallpaperManager.shared.setWallpaperForCurrentAppearance()
    }
}

// Main execution
func printUsage() {
    print("""
    Usage:
      dynamic-wallpaper                    Start listening for theme changes
      dynamic-wallpaper --configure        Configure wallpaper settings
      dynamic-wallpaper --status           Show current configuration
      dynamic-wallpaper --apply            Apply wallpaper for current theme

    Configuration:
      --light-wallpaper <path>             Set light mode wallpaper path
      --dark-wallpaper <path>              Set dark mode wallpaper path
      --light-option <option>              Set light mode display option (tile/stretch/fit/fill/center)
      --dark-option <option>               Set dark mode display option (tile/stretch/fit/fill/center)

    Examples:
      dynamic-wallpaper --configure --light-wallpaper ~/Pictures/light.jpg --light-option fill
      dynamic-wallpaper --configure --dark-wallpaper ~/Pictures/dark.jpg --dark-option fill
    """)
}

let args = CommandLine.arguments

if args.count > 1 {
    if args.contains("--help") || args.contains("-h") {
        printUsage()
        exit(0)
    }

    if args.contains("--status") {
        WallpaperManager.shared.printCurrentConfiguration()
        exit(0)
    }

    if args.contains("--apply") {
        WallpaperManager.shared.setWallpaperForCurrentAppearance()
        exit(0)
    }

    if args.contains("--configure") {
        var lightWallpaper: String?
        var darkWallpaper: String?
        var lightOption: String?
        var darkOption: String?

        for i in 1..<args.count {
            switch args[i] {
            case "--light-wallpaper":
                if i + 1 < args.count {
                    lightWallpaper = (args[i + 1] as NSString).expandingTildeInPath
                }
            case "--dark-wallpaper":
                if i + 1 < args.count {
                    darkWallpaper = (args[i + 1] as NSString).expandingTildeInPath
                }
            case "--light-option":
                if i + 1 < args.count {
                    lightOption = args[i + 1]
                }
            case "--dark-option":
                if i + 1 < args.count {
                    darkOption = args[i + 1]
                }
            default:
                break
            }
        }

        WallpaperManager.shared.configureDefaults(
            lightWallpaper: lightWallpaper,
            darkWallpaper: darkWallpaper,
            lightOption: lightOption,
            darkOption: darkOption
        )

        exit(0)
    }
}

// Default: start listening
print("Dynamic Wallpaper Listener Started")

// Clean up old UUID-based wallpaper files from previous versions
WallpaperManager.shared.cleanupOldTiledWallpapers()

let listener = ThemeChangeListener()
listener.startListening()

// Keep the app running
RunLoop.main.run()
