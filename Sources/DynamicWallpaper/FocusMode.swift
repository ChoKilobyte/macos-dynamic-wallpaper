import Foundation

public struct FocusMode: Equatable {
    public let identifier: String
    public let name: String?

    public init(identifier: String, name: String? = nil) {
        self.identifier = identifier
        self.name = name
    }
}

public enum FocusModeStatus: Equatable {
    case inactive
    case active(FocusMode)
    case unavailable(String)

    public var focusMode: FocusMode? {
        guard case .active(let mode) = self else { return nil }
        return mode
    }

    public var description: String {
        switch self {
        case .inactive:
            return "none"
        case .active(let mode):
            guard let name = mode.name, !name.isEmpty else { return mode.identifier }
            return "\(name) (\(mode.identifier))"
        case .unavailable(let reason):
            return "unavailable (\(reason))"
        }
    }
}

public protocol FocusModeProviding {
    func currentFocusMode() -> FocusModeStatus
}

public final class FocusModeProvider: FocusModeProviding {
    private static let databaseEpoch = 978307200.0
    private static let enabledTriggerSetting = 2

    public static var defaultAssertionsURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/DoNotDisturb/DB/Assertions.json")
    }

    public static var defaultConfigurationsURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/DoNotDisturb/DB/ModeConfigurations.json")
    }

    private let assertionsURL: URL
    private let configurationsURL: URL
    private let now: () -> Date
    private let calendar: Calendar

    public init(
        assertionsURL: URL = FocusModeProvider.defaultAssertionsURL,
        configurationsURL: URL = FocusModeProvider.defaultConfigurationsURL,
        now: @escaping () -> Date = Date.init,
        calendar: Calendar = .current
    ) {
        self.assertionsURL = assertionsURL
        self.configurationsURL = configurationsURL
        self.now = now
        self.calendar = calendar
    }

    public func currentFocusMode() -> FocusModeStatus {
        let assertionsRoot: Any
        do {
            let data = try Data(contentsOf: assertionsURL)
            assertionsRoot = try JSONSerialization.jsonObject(with: data)
        } catch {
            return .unavailable("cannot read focus assertions: \(error.localizedDescription)")
        }

        let configurationsRoot: Any
        do {
            let data = try Data(contentsOf: configurationsURL)
            configurationsRoot = try JSONSerialization.jsonObject(with: data)
        } catch {
            return .unavailable("cannot read focus configurations: \(error.localizedDescription)")
        }

        guard let assertionsDictionary = assertionsRoot as? [String: Any],
              let configurationDictionary = configurationsRoot as? [String: Any] else {
            return .unavailable("focus database has an unexpected format")
        }

        let assertionStores = assertionStoreDictionaries(in: assertionsDictionary)
        guard let store = assertionStores.first else {
            return .inactive
        }

        let configurationEntries = configurationDictionary["data"] as? [[String: Any]]
        let modeConfigurations = configurationEntries?.first?["modeConfigurations"] as? [String: Any] ?? [:]
        let modeNames = modeConfigurations.reduce(into: [String: String]()) { names, entry in
            guard let configuration = entry.value as? [String: Any],
                  let mode = configuration["mode"] as? [String: Any] else { return }
            let identifier = Self.nonEmptyString(mode["modeIdentifier"]) ?? entry.key
            names[identifier] = Self.nonEmptyString(mode["name"]) ?? entry.key
        }

        let turnedOffAt = latestTurnOffTimestamp(in: store)
        var latest: (identifier: String, start: Double)?

        let assertionRecords = store["storeAssertionRecords"] as? [[String: Any]] ?? []
        for record in assertionRecords {
            guard let details = record["assertionDetails"] as? [String: Any],
                  let identifier = Self.nonEmptyString(details["assertionDetailsModeIdentifier"]) else {
                continue
            }
            let start = Self.number(record["assertionStartDateTimestamp"]) ?? 0
            guard start >= turnedOffAt else { continue }
            if latest == nil || start > latest!.start {
                latest = (identifier, start)
            }
        }

        let currentDate = now()
        for entry in modeConfigurations {
            guard let configuration = entry.value as? [String: Any],
                  let mode = configuration["mode"] as? [String: Any],
                  let triggerContainer = configuration["triggers"] as? [String: Any],
                  let triggers = triggerContainer["triggers"] as? [[String: Any]] else {
                continue
            }
            let identifier = Self.nonEmptyString(mode["modeIdentifier"]) ?? entry.key

            for trigger in triggers {
                guard trigger["class"] as? String == "DNDModeConfigurationScheduleTrigger",
                      Self.integer(trigger["enabledSetting"]) == Self.enabledTriggerSetting,
                      let windowStart = scheduleWindowStart(trigger: trigger, now: currentDate) else {
                    continue
                }
                let start = windowStart.timeIntervalSince1970 - Self.databaseEpoch
                guard start > turnedOffAt else { continue }
                if latest == nil || start > latest!.start {
                    latest = (identifier, start)
                }
            }
        }

        guard let latest else {
            return .inactive
        }
        return .active(FocusMode(
            identifier: latest.identifier,
            name: modeNames[latest.identifier]
        ))
    }

    private func assertionStoreDictionaries(in root: [String: Any]) -> [[String: Any]] {
        guard let data = root["data"] as? [[String: Any]] else { return [] }
        return data
    }

    private func latestTurnOffTimestamp(in store: [String: Any]) -> Double {
        let requests = store["storeInvalidationRequestRecords"] as? [[String: Any]] ?? []
        var latest = -Double.infinity
        for request in requests {
            guard let predicate = request["invalidationRequestPredicate"] as? [String: Any],
                  predicate["invalidationPredicateType"] as? String == "any",
                  let timestamp = Self.number(request["invalidationRequestDateTimestamp"]) else {
                continue
            }
            latest = max(latest, timestamp)
        }
        return latest
    }

    private func scheduleWindowStart(trigger: [String: Any], now: Date) -> Date? {
        let startHour = Self.integer(trigger["timePeriodStartTimeHour"]) ?? 0
        let startMinute = Self.integer(trigger["timePeriodStartTimeMinute"]) ?? 0
        let endHour = Self.integer(trigger["timePeriodEndTimeHour"]) ?? 0
        let endMinute = Self.integer(trigger["timePeriodEndTimeMinute"]) ?? 0
        let days = Self.integer(trigger["timePeriodWeekdays"]) ?? 0

        let start = startHour * 60 + startMinute
        let end = endHour * 60 + endMinute
        let minute = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        let jsWeekday = calendar.component(.weekday, from: now) - 1
        let todayBit = Self.weekdayBit(jsWeekday)

        if start < end {
            guard days & todayBit != 0, minute >= start, minute < end else { return nil }
            return startDate(daysAgo: 0, hour: startHour, minute: startMinute, relativeTo: now)
        }

        if minute >= start, days & todayBit != 0 {
            return startDate(daysAgo: 0, hour: startHour, minute: startMinute, relativeTo: now)
        }
        let yesterday = (jsWeekday + 6) % 7
        if minute < end, days & Self.weekdayBit(yesterday) != 0 {
            return startDate(daysAgo: 1, hour: startHour, minute: startMinute, relativeTo: now)
        }
        return nil
    }

    private func startDate(daysAgo: Int, hour: Int, minute: Int, relativeTo now: Date) -> Date? {
        guard let baseDate = calendar.date(byAdding: .day, value: -daysAgo, to: now) else {
            return nil
        }
        var components = calendar.dateComponents([.year, .month, .day], from: baseDate)
        components.hour = hour
        components.minute = minute
        components.second = 0
        return calendar.date(from: components)
    }

    private static func weekdayBit(_ day: Int) -> Int {
        day == 0 ? 64 : 1 << (day - 1)
    }

    private static func nonEmptyString(_ value: Any?) -> String? {
        guard let string = value as? String, !string.isEmpty else { return nil }
        return string
    }

    private static func number(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let number = value as? Double { return number }
        if let number = value as? Int { return Double(number) }
        return nil
    }

    private static func integer(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let number = value as? Int { return number }
        return nil
    }
}
