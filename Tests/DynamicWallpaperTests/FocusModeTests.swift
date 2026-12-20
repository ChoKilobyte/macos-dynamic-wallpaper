import XCTest
@testable import DynamicWallpaper

final class FocusModeTests: XCTestCase {
    func testDefaultConfigurationIsUsedWithoutFocus() throws {
        let (preferences, defaults, suiteName) = try makePreferences()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        preferences.apply(ConfigurationUpdate(
            lightWallpaper: "/default/light.jpg",
            darkWallpaper: "/default/dark.jpg",
            lightOption: .fit,
            darkOption: .center
        ))

        let resolved = preferences.configuration(for: nil)
        XCTAssertEqual(resolved.lightWallpaper, "/default/light.jpg")
        XCTAssertEqual(resolved.darkWallpaper, "/default/dark.jpg")
        XCTAssertEqual(resolved.lightOption, .fit)
        XCTAssertEqual(resolved.darkOption, .center)
    }

    func testFocusConfigurationOverridesOnlyConfiguredValues() throws {
        let (preferences, defaults, suiteName) = try makePreferences()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        preferences.apply(ConfigurationUpdate(
            lightWallpaper: "/default/light.jpg",
            darkWallpaper: "/default/dark.jpg",
            lightOption: .fit,
            darkOption: .center
        ))
        preferences.apply(ConfigurationUpdate(
            lightWallpaper: "/work/light.jpg",
            darkOption: .stretch,
            focusMode: "Work"
        ))

        let resolved = preferences.configuration(for: FocusMode(
            identifier: "com.example.focus.work",
            name: "Work"
        ))
        XCTAssertEqual(resolved.lightWallpaper, "/work/light.jpg")
        XCTAssertEqual(resolved.darkWallpaper, "/default/dark.jpg")
        XCTAssertEqual(resolved.lightOption, .fit)
        XCTAssertEqual(resolved.darkOption, .stretch)
    }

    func testUnconfiguredFocusFallsBackToDefault() throws {
        let (preferences, defaults, suiteName) = try makePreferences()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        preferences.apply(ConfigurationUpdate(
            lightWallpaper: "/default/light.jpg",
            darkWallpaper: "/default/dark.jpg"
        ))
        preferences.apply(ConfigurationUpdate(
            lightWallpaper: "/work/light.jpg",
            focusMode: "Work"
        ))

        let resolved = preferences.configuration(for: FocusMode(
            identifier: "com.example.focus.sleep",
            name: "Sleep"
        ))
        XCTAssertEqual(resolved.lightWallpaper, "/default/light.jpg")
        XCTAssertEqual(resolved.darkWallpaper, "/default/dark.jpg")
    }

    func testFocusProviderReadsActiveModeAndDisplayName() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DynamicWallpaperFocusTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let assertions = directory.appendingPathComponent("Assertions.json")
        let configurations = directory.appendingPathComponent("ModeConfigurations.json")
        try Data(#"{"data":[{"storeAssertionRecords":[{"assertionStartDateTimestamp":0,"assertionDetails":{"assertionDetailsModeIdentifier":"com.example.focus.work"}}],"storeInvalidationRequestRecords":[]}]}"#.utf8).write(to: assertions)
        try Data(#"{"data":[{"modeConfigurations":{"com.example.focus.work":{"mode":{"modeIdentifier":"com.example.focus.work","name":"Work"}}}}]}"#.utf8).write(to: configurations)

        let provider = FocusModeProvider(assertionsURL: assertions, configurationsURL: configurations)
        XCTAssertEqual(provider.currentFocusMode(), .active(FocusMode(
            identifier: "com.example.focus.work",
            name: "Work"
        )))
    }

    func testFocusProviderReportsInactiveWhenThereAreNoAssertions() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DynamicWallpaperFocusTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let assertions = directory.appendingPathComponent("Assertions.json")
        let configurations = directory.appendingPathComponent("ModeConfigurations.json")
        try Data(#"{"data":[]}"#.utf8).write(to: assertions)
        try Data(#"{"data":[]}"#.utf8).write(to: configurations)

        let provider = FocusModeProvider(assertionsURL: assertions, configurationsURL: configurations)
        XCTAssertEqual(provider.currentFocusMode(), .inactive)
    }

    func testFocusProviderReportsUnavailableWhenAssertionsCannotBeRead() {
        let missingURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString)")
            .appendingPathComponent("Assertions.json")
        let provider = FocusModeProvider(
            assertionsURL: missingURL,
            configurationsURL: missingURL
        )

        guard case .unavailable = provider.currentFocusMode() else {
            return XCTFail("Expected unavailable focus status")
        }
    }

    func testFocusProviderUsesNewestAssertionAndIgnoresStaleRecords() throws {
        let directory = try makeFixtureDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let assertions = directory.appendingPathComponent("Assertions.json")
        let configurations = directory.appendingPathComponent("ModeConfigurations.json")
        try writeJSON([
            "data": [[
                "storeAssertionRecords": [
                    ["assertionStartDateTimestamp": databaseTime(date(day: 9, hour: 7, minute: 30)),
                     "assertionDetails": ["assertionDetailsModeIdentifier": "com.example.focus.work"]],
                    ["assertionStartDateTimestamp": databaseTime(date(day: 9, hour: 7, minute: 0)),
                     "assertionDetails": ["assertionDetailsModeIdentifier": "com.example.focus.personal"]]
                ],
                "storeInvalidationRequestRecords": []
            ]]
        ], to: assertions)
        try writeConfigurations(to: configurations)

        let provider = FocusModeProvider(
            assertionsURL: assertions,
            configurationsURL: configurations,
            now: { self.date(day: 9, hour: 7, minute: 45) }
        )
        XCTAssertEqual(provider.currentFocusMode(), .active(FocusMode(
            identifier: "com.example.focus.work",
            name: "Work"
        )))
    }

    func testFocusProviderHonorsTurnOffInvalidation() throws {
        let directory = try makeFixtureDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let assertions = directory.appendingPathComponent("Assertions.json")
        let configurations = directory.appendingPathComponent("ModeConfigurations.json")
        try writeJSON([
            "data": [[
                "storeAssertionRecords": [
                    ["assertionStartDateTimestamp": databaseTime(date(day: 9, hour: 7, minute: 0)),
                     "assertionDetails": ["assertionDetailsModeIdentifier": "com.example.focus.work"]]
                ],
                "storeInvalidationRequestRecords": [[
                    "invalidationRequestDateTimestamp": databaseTime(date(day: 9, hour: 7, minute: 54)),
                    "invalidationRequestPredicate": ["invalidationPredicateType": "any"]
                ]]
            ]]
        ], to: assertions)
        try writeConfigurations(to: configurations)

        let provider = FocusModeProvider(
            assertionsURL: assertions,
            configurationsURL: configurations,
            now: { self.date(day: 9, hour: 7, minute: 55) }
        )
        XCTAssertEqual(provider.currentFocusMode(), .inactive)
    }

    func testFocusProviderResolvesEnabledScheduleWithoutAssertion() throws {
        let directory = try makeFixtureDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let assertions = directory.appendingPathComponent("Assertions.json")
        let configurations = directory.appendingPathComponent("ModeConfigurations.json")
        try writeJSON(["data": [["storeAssertionRecords": [], "storeInvalidationRequestRecords": []]]], to: assertions)
        try writeConfigurations(to: configurations, schedule: [
            "class": "DNDModeConfigurationScheduleTrigger",
            "enabledSetting": 2,
            "timePeriodStartTimeHour": 7,
            "timePeriodStartTimeMinute": 52,
            "timePeriodEndTimeHour": 19,
            "timePeriodEndTimeMinute": 54,
            "timePeriodWeekdays": 16
        ])

        let provider = FocusModeProvider(
            assertionsURL: assertions,
            configurationsURL: configurations,
            now: { self.date(day: 9, hour: 7, minute: 53) }
        )
        XCTAssertEqual(provider.currentFocusMode(), .active(FocusMode(
            identifier: "com.example.focus.work",
            name: "Work"
        )))
    }

    func testFocusProviderKeepsTurnedOffScheduleOff() throws {
        let directory = try makeFixtureDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let assertions = directory.appendingPathComponent("Assertions.json")
        let configurations = directory.appendingPathComponent("ModeConfigurations.json")
        try writeJSON([
            "data": [[
                "storeAssertionRecords": [],
                "storeInvalidationRequestRecords": [[
                    "invalidationRequestDateTimestamp": databaseTime(date(day: 9, hour: 7, minute: 54)),
                    "invalidationRequestPredicate": ["invalidationPredicateType": "any"]
                ]]
            ]]
        ], to: assertions)
        try writeConfigurations(to: configurations, schedule: [
            "class": "DNDModeConfigurationScheduleTrigger",
            "enabledSetting": 2,
            "timePeriodStartTimeHour": 7,
            "timePeriodStartTimeMinute": 52,
            "timePeriodEndTimeHour": 19,
            "timePeriodEndTimeMinute": 54,
            "timePeriodWeekdays": 16
        ])

        let provider = FocusModeProvider(
            assertionsURL: assertions,
            configurationsURL: configurations,
            now: { self.date(day: 9, hour: 7, minute: 55) }
        )
        XCTAssertEqual(provider.currentFocusMode(), .inactive)
    }

    private func makePreferences() throws -> (WallpaperPreferences, UserDefaults, String) {
        let suiteName = "DynamicWallpaperTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        return (WallpaperPreferences(defaults: defaults, legacyDefaults: []), defaults, suiteName)
    }

    private func makeFixtureDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DynamicWallpaperFocusTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func writeJSON(_ object: Any, to url: URL) throws {
        let data = try JSONSerialization.data(withJSONObject: object)
        try data.write(to: url)
    }

    private func writeConfigurations(
        to url: URL,
        schedule: [String: Any]? = nil
    ) throws {
        var configuration: [String: Any] = [
            "mode": ["modeIdentifier": "com.example.focus.work", "name": "Work"]
        ]
        if let schedule {
            configuration["triggers"] = ["triggers": [schedule]]
        }
        try writeJSON([
            "data": [[
                "modeConfigurations": ["com.example.focus.work": configuration]
            ]]
        ], to: url)
    }

    private func date(day: Int, hour: Int, minute: Int, second: Int = 0) -> Date {
        var components = DateComponents()
        components.year = 2026
        components.month = 10
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = second
        return Calendar.current.date(from: components)!
    }

    private func databaseTime(_ date: Date) -> Double {
        date.timeIntervalSince1970 - 978307200
    }
}
