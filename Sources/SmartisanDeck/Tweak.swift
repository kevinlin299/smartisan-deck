import Foundation

/// 入口。由 Bootstrap.m 里的 __attribute__((constructor)) 调用——Swift 文件
/// 不支持该属性，所以那一层放在 Objective-C 里。
@objc(SmartisanBootstrap)
public final class SmartisanBootstrap: NSObject {
    static let version = "0.1.0"

    private static var preferences = SmartisanPreferences.default
    private static var started = false

    static var gridColumns: Int { preferences.columns }
    static var gridRows: Int { preferences.rows }
    static var dockHeight: CGFloat { preferences.dockHeight }
    static var iconScale: CGFloat { preferences.iconScale }
    static var iconCornerRadius: CGFloat { preferences.iconCornerRadius }

    /// 设置面板改完设置会发这个通知。重新读取并让 SpringBoard 重排，
    /// 不要求用户重新 respring。
    @objc static func reload() {
        let previous = preferences
        preferences = SmartisanPreferences.load()
        guard preferences.columns != previous.columns
            || preferences.rows != previous.rows
            || preferences.dockHeight != previous.dockHeight
            || preferences.iconScale != previous.iconScale
            || preferences.iconCornerRadius != previous.iconCornerRadius else { return }

        NSLog("[SmartisanDeck] settings changed, relayout")
        // 布局参数是每次调用时读的，所以只需要让 SpringBoard 重新走一遍
        // 布局流程。SBIconController 是主屏的入口对象。
        guard let cls = NSClassFromString("SBIconController"),
              let controller = cls.perform(NSSelectorFromString("sharedInstance"))?.takeUnretainedValue()
        else { return }
        _ = controller.perform(NSSelectorFromString("relayout"))
    }

    @objc public static func start() {
        guard !started else { return }
        started = true

        preferences = SmartisanPreferences.load()

        let hasListClass = NSClassFromString("SBIconListView") != nil
        let hasDockClass = NSClassFromString("SBDockView") != nil

        NSLog(
            "[SmartisanDeck] %@ init: grid %ldx%ld, SBIconListView=%@, SBDockView=%@",
            version,
            preferences.columns,
            preferences.rows,
            hasListClass ? "found" : "MISSING",
            hasDockClass ? "found" : "MISSING"
        )

        let installed = IconLayout.install(preferences)
        NSLog("[SmartisanDeck] installed %ld hook(s)", installed)
        if installed == 0 {
            NSLog("[SmartisanDeck] no targets hooked — wrong SpringBoard build?")
        }
    }
}
