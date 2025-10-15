import Foundation
import AppKit

class WallpaperManager {
    static let shared = WallpaperManager()

    // UserDefaults keys
    private let lightWallpaperKey = "LightModeWallpaper"
    private let darkWallpaperKey = "DarkModeWallpaper"
    private let lightDisplayOptionKey = "LightModeDisplayOption"
    private let darkDisplayOptionKey = "DarkModeDisplayOption"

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
            return self == .fill || self == .tile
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
        do {
            let workspace = NSWorkspace.shared

            // Get all screens
            for screen in NSScreen.screens {
                var options: [NSWorkspace.DesktopImageOptionKey: Any] = [
                    .imageScaling: displayOption.nsImageScaling.rawValue
                ]

                if displayOption.fillsScreen {
                    options[.allowClipping] = true
                }

                try workspace.setDesktopImageURL(url, for: screen, options: options)
                print("Wallpaper set for screen: \(screen.localizedName) with option: \(displayOption.rawValue)")
            }
        } catch {
            print("Failed to set wallpaper: \(error.localizedDescription)")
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
let listener = ThemeChangeListener()
listener.startListening()

// Keep the app running
RunLoop.main.run()
