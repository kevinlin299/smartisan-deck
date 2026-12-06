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

    /// 读写都走 CFPreferences，而不是直接读 plist 文件。
    ///
    /// SpringBoard 有自己的沙盒，直接 open() /var/mobile/Library/Preferences
    /// 下的文件会被拒绝——表现就是设置 App 写进去了、tweak 读到的全是默认值。
    /// CFPreferences 由 cfprefsd 代为读写，不受调用进程沙盒限制，这是跨进程
    /// 共享设置的正确通道。
    static let domainKey = domain as CFString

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

        func number(_ key: String) -> Double? {
            let value = CFPreferencesCopyAppValue(key as CFString, domainKey)
            return (value as? NSNumber)?.doubleValue
        }

        return SmartisanPreferences(
            columns: int(number("columns"), fallback.columns, range: 3...6),
            rows: int(number("rows"), fallback.rows, range: 3...8),
            iconScale: clamp(number("iconScale") ?? Double(fallback.iconScale), 0.6, 1.0),
            dockEnabled: (CFPreferencesCopyAppValue("dockEnabled" as CFString, domainKey) as? NSNumber)?.boolValue
                ?? fallback.dockEnabled,
            dockHeight: clamp(number("dockHeight") ?? Double(fallback.dockHeight), 60, 140),
            iconCornerRadius: clamp(number("iconCornerRadius") ?? Double(fallback.iconCornerRadius), 0, 40)
        )
    }

    /// 设置 App 侧调用；写入后 cfprefsd 会把变更推给所有进程。
    static func store(_ key: String, _ value: Any) {
        CFPreferencesSetAppValue(key as CFString, value as CFPropertyList, domainKey)
        CFPreferencesAppSynchronize(domainKey)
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
