import Foundation

/// Values read from the same CFPreferences domain as the settings app.
/// The diagnostic distinguishes values present in SpringBoard's view of the
/// domain from fallbacks. A successful app-side write is not proof of either.
struct SmartisanPreferences {
    var columns: Int
    var rows: Int
    var iconScale: CGFloat
    var dockEnabled: Bool
    var dockHeight: CGFloat
    var iconCornerRadius: CGFloat

    private static let domain = "com.xhtx.smartisandeck" as CFString

    static let `default` = SmartisanPreferences(
        columns: 4,
        rows: 5,
        iconScale: 0.88,
        dockEnabled: true,
        dockHeight: 92,
        iconCornerRadius: 22
    )

    static func load() -> SmartisanPreferences { read().preferences }

    static func read() -> (preferences: SmartisanPreferences, hasRows: Bool) {
        func number(_ key: String) -> NSNumber? {
            CFPreferencesCopyAppValue(key as CFString, domain) as? NSNumber
        }

        let rows = number("rows")
        let preferences = decode { $0 == "rows" ? rows : number($0) }
        return (preferences, rows != nil)
    }

    static func synchronize() {
        CFPreferencesAppSynchronize(domain)
    }

    static func decode(_ number: (String) -> NSNumber?) -> SmartisanPreferences {
        let fallback = SmartisanPreferences.default
        func double(_ key: String) -> Double? {
            guard let value = number(key)?.doubleValue, value.isFinite else { return nil }
            return value
        }
        return SmartisanPreferences(
            columns: int(double("columns"), fallback.columns, range: 3...6),
            rows: int(double("rows"), fallback.rows, range: 3...8),
            iconScale: clamp(double("iconScale") ?? Double(fallback.iconScale), 0.6, 1.0),
            dockEnabled: number("dockEnabled")?.boolValue ?? fallback.dockEnabled,
            dockHeight: clamp(double("dockHeight") ?? Double(fallback.dockHeight), 60, 140),
            iconCornerRadius: clamp(double("iconCornerRadius") ?? Double(fallback.iconCornerRadius), 0, 40)
        )
    }

    private static func int(_ value: Double?, _ fallback: Int, range: ClosedRange<Int>) -> Int {
        guard let rounded = value?.rounded(),
              (Double(range.lowerBound)...Double(range.upperBound)).contains(rounded) else { return fallback }
        return Int(rounded)
    }

    private static func clamp(_ value: Double, _ lower: Double, _ upper: Double) -> CGFloat {
        CGFloat(min(max(value, lower), upper))
    }
}
