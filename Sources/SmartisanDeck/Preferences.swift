import Foundation

/// Layout settings, shared by SpringBoard and the settings app.
///
/// These are NOT read through `UserDefaults(suiteName:)`. A suite that is not
/// an app group resolves to `Library/Preferences/<suite>.plist` *inside the
/// calling process's sandbox*, so SpringBoard and the settings app would each
/// read and write their own private copy and never see each other's values —
/// which is exactly what happened: the pane saved, the home screen did not
/// change. Both sides therefore use the same file under the mobile user's
/// preferences directory, which both processes can read and write.
struct SmartisanPreferences {
    var columns: Int
    var rows: Int
    var iconScale: CGFloat
    var dockEnabled: Bool
    var dockHeight: CGFloat
    var iconCornerRadius: CGFloat

    static let domain = "com.xhtx.smartisandeck"

    /// Shared between processes. RootHide and rootless both keep the mobile
    /// user's real home at /var/mobile; the jailbreak prefix does not apply to
    /// user data.
    static let sharedPath = "/var/mobile/Library/Preferences/\(domain).plist"

    /// Posted by the settings app after a change so SpringBoard can relayout.
    static let changedNotification = Notification.Name("\(domain).changed")

    static let `default` = SmartisanPreferences(
        columns: 4,
        rows: 5,
        iconScale: 0.88,
        dockEnabled: true,
        dockHeight: 92,
        iconCornerRadius: 22
    )

    static func load() -> SmartisanPreferences {
        let fallback = SmartisanPreferences.default
        guard let raw = NSDictionary(contentsOfFile: sharedPath) else { return fallback }

        func number(_ key: String) -> Double? {
            (raw[key] as? NSNumber)?.doubleValue
        }

        return SmartisanPreferences(
            columns: int(number("columns"), fallback.columns, range: 3...6),
            rows: int(number("rows"), fallback.rows, range: 3...8),
            iconScale: clamp(number("iconScale") ?? Double(fallback.iconScale), 0.6, 1.0),
            dockEnabled: (raw["dockEnabled"] as? NSNumber)?.boolValue ?? fallback.dockEnabled,
            dockHeight: clamp(number("dockHeight") ?? Double(fallback.dockHeight), 60, 140),
            iconCornerRadius: clamp(number("iconCornerRadius") ?? Double(fallback.iconCornerRadius), 0, 40)
        )
    }

    /// Writes one value, leaving the rest of the file untouched.
    static func store(_ key: String, _ value: Any) {
        let directory = (sharedPath as NSString).deletingLastPathComponent
        try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)

        let current = NSMutableDictionary(contentsOfFile: sharedPath) ?? NSMutableDictionary()
        current[key] = value
        current.write(toFile: sharedPath, atomically: true)
    }

    /// A stored value outside `range` is treated as absent: a 0-column grid
    /// is a blank home screen, not a setting.
    private static func int(_ value: Double?, _ fallback: Int, range: ClosedRange<Int>) -> Int {
        guard let value else { return fallback }
        let rounded = Int(value.rounded())
        return range.contains(rounded) ? rounded : fallback
    }

    private static func clamp(_ value: Double, _ lower: Double, _ upper: Double) -> CGFloat {
        CGFloat(min(max(value, lower), upper))
    }
}
