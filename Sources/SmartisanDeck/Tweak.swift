import Foundation
import ObjectiveC.runtime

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
        // 用 objc_msgSend 而不是 perform：perform 对不是对象返回值的
        // 选择器会报错，而这里两处返回类型都只能算 "对象或空"。
        guard let cls: AnyClass = NSClassFromString("SBIconController"),
              let shared = class_getClassMethod(cls, NSSelectorFromString("sharedInstance"))
        else { return }
        typealias SharedFn = @convention(c) (AnyClass, Selector) -> Unmanaged<AnyObject>?
        guard let controller = unsafeBitCast(method_getImplementation(shared), to: SharedFn.self)(
            cls, NSSelectorFromString("sharedInstance")
        )?.takeUnretainedValue() else { return }

        let relayout = NSSelectorFromString("relayout")
        guard class_getInstanceMethod(type(of: controller), relayout) != nil else { return }
        typealias VoidFn = @convention(c) (AnyObject, Selector) -> Void
        unsafeBitCast(
            method_getImplementation(class_getInstanceMethod(type(of: controller), relayout)!),
            to: VoidFn.self
        )(controller, relayout)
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
