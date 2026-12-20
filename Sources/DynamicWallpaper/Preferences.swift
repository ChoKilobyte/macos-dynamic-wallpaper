import Foundation

public enum WallpaperDefaults {
    public static let suiteName = "com.jasonwoodland.dynamic-wallpaper"
    public static let legacySuiteNames = ["com.apple.dt.Xcode"]

    public enum Key: String, CaseIterable {
        case lightWallpaper = "LightModeWallpaper"
        case darkWallpaper = "DarkModeWallpaper"
        case lightDisplayOption = "LightModeDisplayOption"
        case darkDisplayOption = "DarkModeDisplayOption"
        case allDesktopsFallback = "AllDesktopsFallback"
        case lastFilenameIndex = "LastFilenameIndex"
        case focusModeConfigurations = "FocusModeConfigurations"
    }
}

public struct FocusWallpaperConfiguration: Codable, Equatable {
    public var lightWallpaper: String?
    public var darkWallpaper: String?
    public var lightOption: DisplayOption?
    public var darkOption: DisplayOption?

    public init(
        lightWallpaper: String? = nil,
        darkWallpaper: String? = nil,
        lightOption: DisplayOption? = nil,
        darkOption: DisplayOption? = nil
    ) {
        self.lightWallpaper = lightWallpaper
        self.darkWallpaper = darkWallpaper
        self.lightOption = lightOption
        self.darkOption = darkOption
    }
}

public struct WallpaperConfiguration: Equatable {
    public var lightWallpaper: String?
    public var darkWallpaper: String?
    public var lightOption: DisplayOption
    public var darkOption: DisplayOption
    public var allDesktopsFallback: Bool

    public init(
        lightWallpaper: String? = nil,
        darkWallpaper: String? = nil,
        lightOption: DisplayOption = DisplayOption.defaultOption,
        darkOption: DisplayOption = DisplayOption.defaultOption,
        allDesktopsFallback: Bool = false
    ) {
        self.lightWallpaper = lightWallpaper
        self.darkWallpaper = darkWallpaper
        self.lightOption = lightOption
        self.darkOption = darkOption
        self.allDesktopsFallback = allDesktopsFallback
    }
}

public struct ConfigurationUpdate: Equatable {
    public var lightWallpaper: String?
    public var darkWallpaper: String?
    public var lightOption: DisplayOption?
    public var darkOption: DisplayOption?
    public var allDesktopsFallback: Bool?
    public var focusMode: String?

    public init(
        lightWallpaper: String? = nil,
        darkWallpaper: String? = nil,
        lightOption: DisplayOption? = nil,
        darkOption: DisplayOption? = nil,
        allDesktopsFallback: Bool? = nil,
        focusMode: String? = nil
    ) {
        self.lightWallpaper = lightWallpaper
        self.darkWallpaper = darkWallpaper
        self.lightOption = lightOption
        self.darkOption = darkOption
        self.allDesktopsFallback = allDesktopsFallback
        self.focusMode = focusMode
    }

    var hasChanges: Bool {
        lightWallpaper != nil ||
            darkWallpaper != nil ||
            lightOption != nil ||
            darkOption != nil ||
            allDesktopsFallback != nil
    }

    var hasOptions: Bool {
        hasChanges || focusMode != nil
    }
}

public final class WallpaperPreferences {
    private let defaults: UserDefaults
    private let legacyDefaults: [UserDefaults]

    public static func defaultDefaults() -> UserDefaults {
        guard let defaults = UserDefaults(suiteName: WallpaperDefaults.suiteName) else {
            fatalError("Unable to create UserDefaults suite: \(WallpaperDefaults.suiteName)")
        }
        return defaults
    }

    public static func defaultLegacyDefaults() -> [UserDefaults] {
        [UserDefaults.standard] + WallpaperDefaults.legacySuiteNames.compactMap { UserDefaults(suiteName: $0) }
    }

    public init(
        defaults: UserDefaults = WallpaperPreferences.defaultDefaults(),
        legacyDefaults: [UserDefaults]? = nil
    ) {
        self.defaults = defaults
        self.legacyDefaults = legacyDefaults ?? WallpaperPreferences.defaultLegacyDefaults()
    }

    public func configuration() -> WallpaperConfiguration {
        migrateLegacyValuesIfNeeded()

        return WallpaperConfiguration(
            lightWallpaper: defaults.string(forKey: WallpaperDefaults.Key.lightWallpaper.rawValue),
            darkWallpaper: defaults.string(forKey: WallpaperDefaults.Key.darkWallpaper.rawValue),
            lightOption: displayOption(forKey: .lightDisplayOption),
            darkOption: displayOption(forKey: .darkDisplayOption),
            allDesktopsFallback: bool(forKey: .allDesktopsFallback, defaultValue: false)
        )
    }

    public func configuration(for focus: FocusMode?) -> WallpaperConfiguration {
        let base = configuration()
        guard let focus else { return base }

        let configurations = focusConfigurations()
        let override = configurations[focus.identifier] ?? focus.name.flatMap { configurations[$0] }
        guard let override else { return base }

        return WallpaperConfiguration(
            lightWallpaper: override.lightWallpaper ?? base.lightWallpaper,
            darkWallpaper: override.darkWallpaper ?? base.darkWallpaper,
            lightOption: override.lightOption ?? base.lightOption,
            darkOption: override.darkOption ?? base.darkOption,
            allDesktopsFallback: base.allDesktopsFallback
        )
    }

    public func focusConfigurations() -> [String: FocusWallpaperConfiguration] {
        guard let data = defaults.data(forKey: WallpaperDefaults.Key.focusModeConfigurations.rawValue),
              let configurations = try? JSONDecoder().decode([String: FocusWallpaperConfiguration].self, from: data) else {
            return [:]
        }
        return configurations
    }

    public func apply(_ update: ConfigurationUpdate) {
        if update.focusMode == nil {
            if let lightWallpaper = update.lightWallpaper {
                defaults.set(lightWallpaper, forKey: WallpaperDefaults.Key.lightWallpaper.rawValue)
            }
            if let darkWallpaper = update.darkWallpaper {
                defaults.set(darkWallpaper, forKey: WallpaperDefaults.Key.darkWallpaper.rawValue)
            }
            if let lightOption = update.lightOption {
                defaults.set(lightOption.rawValue, forKey: WallpaperDefaults.Key.lightDisplayOption.rawValue)
            }
            if let darkOption = update.darkOption {
                defaults.set(darkOption.rawValue, forKey: WallpaperDefaults.Key.darkDisplayOption.rawValue)
            }
        }

        if let allDesktopsFallback = update.allDesktopsFallback {
            defaults.set(allDesktopsFallback, forKey: WallpaperDefaults.Key.allDesktopsFallback.rawValue)
        }

        if let focusMode = update.focusMode {
            apply(update, toFocusMode: focusMode)
        }
    }

    public func nextTiledFilenameIndex() -> Int {
        migrateLegacyValuesIfNeeded()
        let lastIndex = defaults.integer(forKey: WallpaperDefaults.Key.lastFilenameIndex.rawValue)
        let currentIndex = lastIndex == 1 ? 2 : 1
        defaults.set(currentIndex, forKey: WallpaperDefaults.Key.lastFilenameIndex.rawValue)
        return currentIndex
    }

    private func apply(_ update: ConfigurationUpdate, toFocusMode focusMode: String) {
        var configurations = focusConfigurations()
        var configuration = configurations[focusMode] ?? FocusWallpaperConfiguration()

        if let lightWallpaper = update.lightWallpaper {
            configuration.lightWallpaper = lightWallpaper
        }
        if let darkWallpaper = update.darkWallpaper {
            configuration.darkWallpaper = darkWallpaper
        }
        if let lightOption = update.lightOption {
            configuration.lightOption = lightOption
        }
        if let darkOption = update.darkOption {
            configuration.darkOption = darkOption
        }

        configurations[focusMode] = configuration
        guard let data = try? JSONEncoder().encode(configurations) else { return }
        defaults.set(data, forKey: WallpaperDefaults.Key.focusModeConfigurations.rawValue)
    }

    private func displayOption(forKey key: WallpaperDefaults.Key) -> DisplayOption {
        guard let value = defaults.string(forKey: key.rawValue) else {
            return DisplayOption.defaultOption
        }
        return DisplayOption(rawValue: value) ?? DisplayOption.defaultOption
    }

    private func bool(forKey key: WallpaperDefaults.Key, defaultValue: Bool) -> Bool {
        guard defaults.object(forKey: key.rawValue) != nil else {
            return defaultValue
        }
        return defaults.bool(forKey: key.rawValue)
    }

    private func migrateLegacyValuesIfNeeded() {
        guard !legacyDefaults.isEmpty else { return }

        migrateStringKey(.lightWallpaper)
        migrateStringKey(.darkWallpaper)
        migrateStringKey(.lightDisplayOption)
        migrateStringKey(.darkDisplayOption)
        migrateBoolKey(.allDesktopsFallback)
        migrateIntegerKey(.lastFilenameIndex)
    }

    private func migrateStringKey(_ key: WallpaperDefaults.Key) {
        guard defaults.object(forKey: key.rawValue) == nil else { return }

        for legacyDefaults in legacyDefaults {
            if let value = legacyDefaults.string(forKey: key.rawValue) {
                defaults.set(value, forKey: key.rawValue)
                return
            }
        }
    }

    private func migrateBoolKey(_ key: WallpaperDefaults.Key) {
        guard defaults.object(forKey: key.rawValue) == nil else { return }

        for legacyDefaults in legacyDefaults where legacyDefaults.object(forKey: key.rawValue) != nil {
            defaults.set(legacyDefaults.bool(forKey: key.rawValue), forKey: key.rawValue)
            return
        }
    }

    private func migrateIntegerKey(_ key: WallpaperDefaults.Key) {
        guard defaults.object(forKey: key.rawValue) == nil else { return }

        for legacyDefaults in legacyDefaults where legacyDefaults.object(forKey: key.rawValue) != nil {
            defaults.set(legacyDefaults.integer(forKey: key.rawValue), forKey: key.rawValue)
            return
        }
    }
}
