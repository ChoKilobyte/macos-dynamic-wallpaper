import XCTest
@testable import DynamicWallpaper

final class CLIParserTests: XCTestCase {
    private let parser = CLIParser()

    func testNoArgumentsStartsListener() throws {
        XCTAssertEqual(try parser.parse(["dynamic-wallpaper"]), .listen)
    }

    func testConfigureParsesWallpaperOptionsAndFallback() throws {
        let command = try parser.parse([
            "dynamic-wallpaper",
            "--configure",
            "--light-wallpaper", "~/Pictures/light.jpg",
            "--dark-wallpaper", "/tmp/dark.jpg",
            "--light-option", "fit",
            "--dark-option", "tile",
            "--all-desktops-fallback", "enabled"
        ])

        XCTAssertEqual(command, .configure(ConfigurationUpdate(
            lightWallpaper: ("~/Pictures/light.jpg" as NSString).expandingTildeInPath,
            darkWallpaper: "/tmp/dark.jpg",
            lightOption: .fit,
            darkOption: .tile,
            allDesktopsFallback: true
        )))
    }

    func testRejectsUnknownFlag() {
        XCTAssertThrowsError(try parser.parse(["dynamic-wallpaper", "--wat"])) { error in
            XCTAssertEqual(error as? CLIError, .unknownArgument("--wat"))
        }
    }

    func testRejectsMissingValue() {
        XCTAssertThrowsError(try parser.parse(["dynamic-wallpaper", "--configure", "--light-wallpaper"])) { error in
            XCTAssertEqual(error as? CLIError, .missingValue("--light-wallpaper"))
        }
    }

    func testRejectsInvalidDisplayOption() {
        XCTAssertThrowsError(try parser.parse(["dynamic-wallpaper", "--configure", "--dark-option", "zoom"])) { error in
            XCTAssertEqual(error as? CLIError, .invalidDisplayOption("zoom"))
        }
    }

    func testRejectsInvalidFallbackValue() {
        XCTAssertThrowsError(try parser.parse(["dynamic-wallpaper", "--configure", "--all-desktops-fallback", "maybe"])) { error in
            XCTAssertEqual(error as? CLIError, .invalidFallbackValue("maybe"))
        }
    }

    func testRejectsConfigureWithoutChanges() {
        XCTAssertThrowsError(try parser.parse(["dynamic-wallpaper", "--configure"])) { error in
            XCTAssertEqual(error as? CLIError, .emptyConfiguration)
        }
    }

    func testConfigureParsesFocusScopedWallpaper() throws {
        let command = try parser.parse([
            "dynamic-wallpaper",
            "--configure",
            "--focus", "Work",
            "--light-wallpaper", "/tmp/work-light.jpg"
        ])

        XCTAssertEqual(command, .configure(ConfigurationUpdate(
            lightWallpaper: "/tmp/work-light.jpg",
            focusMode: "Work"
        )))
    }

    func testRejectsEmptyFocusMode() {
        XCTAssertThrowsError(try parser.parse([
            "dynamic-wallpaper",
            "--configure",
            "--focus", "  ",
            "--light-wallpaper", "/tmp/light.jpg"
        ])) { error in
            XCTAssertEqual(error as? CLIError, .invalidFocusMode)
        }
    }

    func testFocusOptionRequiresConfigure() {
        XCTAssertThrowsError(try parser.parse([
            "dynamic-wallpaper",
            "--status",
            "--focus", "Work"
        ])) { error in
            XCTAssertEqual(error as? CLIError, .optionsRequireConfigure)
        }
    }

    func testRejectsMultipleCommands() {
        XCTAssertThrowsError(try parser.parse(["dynamic-wallpaper", "--status", "--apply"])) { error in
            XCTAssertEqual(error as? CLIError, .multipleCommands)
        }
    }
}
