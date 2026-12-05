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
