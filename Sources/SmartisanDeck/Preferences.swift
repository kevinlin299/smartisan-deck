import Foundation

/// Layout settings, read from the tweak's own defaults domain.
///
/// Kept as plain types with no SpringBoard imports so it can be unit-tested on
/// a host machine and so the layout code never depends on UIKit values.
struct SmartisanPreferences {
    var columns: Int
    var rows: Int
    var iconScale: CGFloat
    var dockEnabled: Bool
    var dockHeight: CGFloat
    var iconCornerRadius: CGFloat

    static let domain = "com.xhtx.smartisandeck"

    // The 4x5 grid is the one thing that identifies the look, so it is the
    // default; everything else can be off without the result looking wrong.
    static let `default` = SmartisanPreferences(
        columns: 4,
        rows: 5,
        iconScale: 0.88,
        dockEnabled: true,
        dockHeight: 92,
        iconCornerRadius: 22
    )

    static func load() -> SmartisanPreferences {
        guard let defaults = UserDefaults(suiteName: domain) else { return .default }
        return SmartisanPreferences(
            columns: int(defaults, "columns", .default.columns, range: 3...6),
            rows: int(defaults, "rows", .default.rows, range: 3...8),
            iconScale: clamp(defaults.object(forKey: "iconScale") as? Double ?? Double(.default.iconScale), 0.6, 1.0),
            dockEnabled: defaults.object(forKey: "dockEnabled") as? Bool ?? .default.dockEnabled,
            dockHeight: clamp(defaults.object(forKey: "dockHeight") as? Double ?? Double(.default.dockHeight), 60, 140),
            iconCornerRadius: clamp(defaults.object(forKey: "iconCornerRadius") as? Double ?? Double(.default.iconCornerRadius), 0, 40)
        )
    }

    /// A stored value outside `range` is treated as absent. The alternative is a
    /// grid the layout cannot draw, which shows as a blank home screen rather
    /// than as a bad setting.
    private static func clamp(_ value: Double, _ lower: Double, _ upper: Double) -> CGFloat {
        CGFloat(min(max(value, lower), upper))
    }

    private static func int(_ defaults: UserDefaults, _ key: String, _ fallback: Int, range: ClosedRange<Int>) -> Int {
        guard let stored = defaults.object(forKey: key) as? Int, range.contains(stored) else {
            return fallback
        }
        return stored
    }
}
