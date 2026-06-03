import Foundation

public enum ConfigurationValidationError: Error, Equatable, CustomStringConvertible {
    case wallpaperNotFound(String)
    case wallpaperPathIsDirectory(String)
    case wallpaperNotRegularFile(String)
    case wallpaperNotReadable(String)

    public var description: String {
        switch self {
        case .wallpaperNotFound(let path):
            return "Wallpaper file not found: \(path)"
        case .wallpaperPathIsDirectory(let path):
            return "Wallpaper path is a directory, not a file: \(path)"
        case .wallpaperNotRegularFile(let path):
            return "Wallpaper path is not a regular file: \(path)"
        case .wallpaperNotReadable(let path):
            return "Wallpaper file is not readable: \(path)"
        }
    }
}

public struct ConfigurationValidator {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func validate(_ update: ConfigurationUpdate) throws {
        try validateWallpaperPath(update.lightWallpaper)
        try validateWallpaperPath(update.darkWallpaper)
    }

    private func validateWallpaperPath(_ path: String?) throws {
        guard let path else { return }

        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: path, isDirectory: &isDirectory) else {
            throw ConfigurationValidationError.wallpaperNotFound(path)
        }
        guard !isDirectory.boolValue else {
            throw ConfigurationValidationError.wallpaperPathIsDirectory(path)
        }

        let resourceValues = try? URL(fileURLWithPath: path).resourceValues(forKeys: [.isRegularFileKey])
        guard resourceValues?.isRegularFile == true else {
            throw ConfigurationValidationError.wallpaperNotRegularFile(path)
        }

        guard fileManager.isReadableFile(atPath: path) else {
            throw ConfigurationValidationError.wallpaperNotReadable(path)
        }
    }
}
