import XCTest
@testable import DynamicWallpaper

final class ConfigurationTests: XCTestCase {
    func testDisplayOptionAllowedValuesAreStable() {
        XCTAssertEqual(DisplayOption.allowedValues, ["tile", "stretch", "fit", "fill", "center"])
        XCTAssertEqual(DisplayOption.defaultOption, .fill)
    }

    func testPreferencesUseExplicitSuiteDomain() {
        XCTAssertEqual(WallpaperDefaults.suiteName, "com.jasonwoodland.dynamic-wallpaper")
        XCTAssertEqual(WallpaperDefaults.legacySuiteNames, ["com.apple.dt.Xcode"])
    }

    func testPreferencesReadAndWriteExplicitDefaults() throws {
        let suiteName = "DynamicWallpaperTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let preferences = WallpaperPreferences(defaults: defaults, legacyDefaults: [])
        preferences.apply(ConfigurationUpdate(
            lightWallpaper: "/tmp/light.jpg",
            darkWallpaper: "/tmp/dark.jpg",
            lightOption: .center,
            darkOption: .stretch,
            allDesktopsFallback: true
        ))

        XCTAssertEqual(defaults.string(forKey: WallpaperDefaults.Key.lightWallpaper.rawValue), "/tmp/light.jpg")
        XCTAssertEqual(defaults.string(forKey: WallpaperDefaults.Key.darkWallpaper.rawValue), "/tmp/dark.jpg")
        XCTAssertEqual(defaults.string(forKey: WallpaperDefaults.Key.lightDisplayOption.rawValue), "center")
        XCTAssertEqual(defaults.string(forKey: WallpaperDefaults.Key.darkDisplayOption.rawValue), "stretch")
        XCTAssertTrue(defaults.bool(forKey: WallpaperDefaults.Key.allDesktopsFallback.rawValue))

        XCTAssertEqual(preferences.configuration(), WallpaperConfiguration(
            lightWallpaper: "/tmp/light.jpg",
            darkWallpaper: "/tmp/dark.jpg",
            lightOption: .center,
            darkOption: .stretch,
            allDesktopsFallback: true
        ))
    }

    func testPreferencesMigrateLegacyValuesWhenExplicitSuiteIsEmpty() throws {
        let suiteName = "DynamicWallpaperTests.\(UUID().uuidString)"
        let legacySuiteName = "DynamicWallpaperTests.Legacy.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        let legacy = try XCTUnwrap(UserDefaults(suiteName: legacySuiteName))
        defer {
            defaults.removePersistentDomain(forName: suiteName)
            legacy.removePersistentDomain(forName: legacySuiteName)
        }

        legacy.set("/legacy/light.jpg", forKey: WallpaperDefaults.Key.lightWallpaper.rawValue)
        legacy.set("tile", forKey: WallpaperDefaults.Key.darkDisplayOption.rawValue)
        legacy.set(true, forKey: WallpaperDefaults.Key.allDesktopsFallback.rawValue)

        let preferences = WallpaperPreferences(defaults: defaults, legacyDefaults: [legacy])
        let configuration = preferences.configuration()

        XCTAssertEqual(configuration.lightWallpaper, "/legacy/light.jpg")
        XCTAssertEqual(configuration.darkOption, .tile)
        XCTAssertTrue(configuration.allDesktopsFallback)
        XCTAssertEqual(defaults.string(forKey: WallpaperDefaults.Key.lightWallpaper.rawValue), "/legacy/light.jpg")
        XCTAssertEqual(defaults.string(forKey: WallpaperDefaults.Key.darkDisplayOption.rawValue), "tile")
        XCTAssertTrue(defaults.bool(forKey: WallpaperDefaults.Key.allDesktopsFallback.rawValue))
    }

    func testValidatorRejectsMissingWallpaperPath() {
        let validator = ConfigurationValidator()
        let missingPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("DynamicWallpaperTests-\(UUID().uuidString)")
            .appendingPathComponent("does-not-exist.jpg")
            .path

        XCTAssertThrowsError(try validator.validate(ConfigurationUpdate(lightWallpaper: missingPath))) { error in
            XCTAssertEqual(error as? ConfigurationValidationError, .wallpaperNotFound(missingPath))
        }
    }

    func testValidatorRejectsReadableNonRegularFile() {
        let validator = ConfigurationValidator()

        XCTAssertThrowsError(try validator.validate(ConfigurationUpdate(lightWallpaper: "/dev/null"))) { error in
            XCTAssertEqual(error as? ConfigurationValidationError, .wallpaperNotRegularFile("/dev/null"))
        }
    }

    func testValidatorAcceptsExistingRegularFile() throws {
        let fileManager = FileManager.default
        let directory = fileManager.temporaryDirectory.appendingPathComponent("DynamicWallpaperTests-\(UUID().uuidString)")
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: directory) }

        let image = directory.appendingPathComponent("light.jpg")
        try Data("not actually an image".utf8).write(to: image)

        let validator = ConfigurationValidator()
        XCTAssertNoThrow(try validator.validate(ConfigurationUpdate(lightWallpaper: image.path)))
    }
}
