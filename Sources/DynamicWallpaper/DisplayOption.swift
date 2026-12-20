import AppKit
import Foundation

public enum DisplayOption: String, CaseIterable, Equatable, Codable {
    case tile
    case stretch
    case fit
    case fill
    case center

    public static let defaultOption: DisplayOption = .fill
    public static let allowedValues: [String] = DisplayOption.allCases.map(\.rawValue)

    var nsImageScaling: NSImageScaling {
        switch self {
        case .tile, .center:
            return .scaleNone
        case .stretch:
            return .scaleAxesIndependently
        case .fit, .fill:
            return .scaleProportionallyUpOrDown
        }
    }

    var allowsClipping: Bool {
        self == .fill
    }
}
