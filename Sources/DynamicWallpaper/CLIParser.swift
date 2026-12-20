import Foundation

public enum Command: Equatable {
    case listen
    case help
    case status
    case apply
    case configure(ConfigurationUpdate)
}

public enum CLIError: Error, Equatable, CustomStringConvertible {
    case unknownArgument(String)
    case unexpectedArgument(String)
    case missingValue(String)
    case invalidDisplayOption(String)
    case invalidFallbackValue(String)
    case invalidFocusMode
    case emptyConfiguration
    case multipleCommands
    case optionsRequireConfigure

    public var description: String {
        switch self {
        case .unknownArgument(let argument):
            return "Unknown argument: \(argument)"
        case .unexpectedArgument(let argument):
            return "Unexpected argument: \(argument)"
        case .missingValue(let argument):
            return "Missing value for \(argument)"
        case .invalidDisplayOption(let value):
            return "Invalid display option '\(value)'. Expected one of: \(DisplayOption.allowedValues.joined(separator: ", "))"
        case .invalidFallbackValue(let value):
            return "Invalid all-desktops fallback value '\(value)'. Expected enabled or disabled."
        case .invalidFocusMode:
            return "Focus mode name cannot be empty."
        case .emptyConfiguration:
            return "--configure requires at least one setting to change."
        case .multipleCommands:
            return "Specify only one command."
        case .optionsRequireConfigure:
            return "Wallpaper options require --configure."
        }
    }
}

public struct CLIParser {
    public init() {}

    public func parse(_ arguments: [String]) throws -> Command {
        let tokens = Array(arguments.dropFirst())
        guard !tokens.isEmpty else { return .listen }

        var command: ParsedCommand?
        var update = ConfigurationUpdate()
        var index = 0

        while index < tokens.count {
            let token = tokens[index]

            switch token {
            case "--help", "-h":
                try setCommand(.help, current: &command)
                index += 1
            case "--status":
                try setCommand(.status, current: &command)
                index += 1
            case "--apply":
                try setCommand(.apply, current: &command)
                index += 1
            case "--configure":
                try setCommand(.configure, current: &command)
                index += 1
            case "--light-wallpaper":
                update.lightWallpaper = try value(after: token, in: tokens, at: index).expandingTildeInPath
                index += 2
            case "--dark-wallpaper":
                update.darkWallpaper = try value(after: token, in: tokens, at: index).expandingTildeInPath
                index += 2
            case "--light-option":
                let rawValue = try value(after: token, in: tokens, at: index)
                guard let option = DisplayOption(rawValue: rawValue) else {
                    throw CLIError.invalidDisplayOption(rawValue)
                }
                update.lightOption = option
                index += 2
            case "--dark-option":
                let rawValue = try value(after: token, in: tokens, at: index)
                guard let option = DisplayOption(rawValue: rawValue) else {
                    throw CLIError.invalidDisplayOption(rawValue)
                }
                update.darkOption = option
                index += 2
            case "--all-desktops-fallback":
                let rawValue = try value(after: token, in: tokens, at: index)
                update.allDesktopsFallback = try parseFallback(rawValue)
                index += 2
            case "--focus":
                let rawValue = try value(after: token, in: tokens, at: index)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !rawValue.isEmpty else {
                    throw CLIError.invalidFocusMode
                }
                update.focusMode = rawValue
                index += 2
            default:
                if token.hasPrefix("-") {
                    throw CLIError.unknownArgument(token)
                }
                throw CLIError.unexpectedArgument(token)
            }
        }

        guard let command else {
            if update.hasOptions {
                throw CLIError.optionsRequireConfigure
            }
            return .listen
        }

        switch command {
        case .help:
            guard !update.hasOptions else { throw CLIError.optionsRequireConfigure }
            return .help
        case .status:
            guard !update.hasOptions else { throw CLIError.optionsRequireConfigure }
            return .status
        case .apply:
            guard !update.hasOptions else { throw CLIError.optionsRequireConfigure }
            return .apply
        case .configure:
            guard update.hasChanges else { throw CLIError.emptyConfiguration }
            return .configure(update)
        }
    }

    private func setCommand(_ newCommand: ParsedCommand, current: inout ParsedCommand?) throws {
        guard current == nil else { throw CLIError.multipleCommands }
        current = newCommand
    }

    private func value(after option: String, in tokens: [String], at index: Int) throws -> String {
        guard index + 1 < tokens.count else {
            throw CLIError.missingValue(option)
        }

        let value = tokens[index + 1]
        if value.hasPrefix("--") {
            throw CLIError.missingValue(option)
        }
        return value
    }

    private func parseFallback(_ rawValue: String) throws -> Bool {
        switch rawValue.lowercased() {
        case "enabled", "enable", "true", "yes", "on", "1":
            return true
        case "disabled", "disable", "false", "no", "off", "0":
            return false
        default:
            throw CLIError.invalidFallbackValue(rawValue)
        }
    }
}

private enum ParsedCommand {
    case help
    case status
    case apply
    case configure
}

private extension String {
    var expandingTildeInPath: String {
        (self as NSString).expandingTildeInPath
    }
}
