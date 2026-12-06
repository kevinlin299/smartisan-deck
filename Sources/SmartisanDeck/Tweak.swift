import Foundation
import ObjectiveC.runtime
import UIKit

/// 入口。由 Bootstrap.m 里的 __attribute__((constructor)) 调用——Swift 文件
/// 不支持该属性，所以那一层放在 Objective-C 里。
@objc(SmartisanBootstrap)
public final class SmartisanBootstrap: NSObject {
    static let version = "0.5.0"

    private static var started = false

    @objc public static func start() {
        guard !started else { return }
        started = true

        let preferences = SmartisanPreferences.load()
        let hasList = NSClassFromString("SBIconListView") != nil
        let hasDock = NSClassFromString("SBDockView") != nil

        NSLog(
            "[SmartisanDeck] %@ init: grid %ldx%ld scale %.2f radius %.1f, SBIconListView=%@, SBDockView=%@, settings=%@",
            version,
            preferences.columns,
            preferences.rows,
            preferences.iconScale,
            preferences.iconCornerRadius,
            hasList ? "found" : "MISSING",
            hasDock ? "found" : "MISSING",
            FileManager.default.fileExists(atPath: SmartisanPreferences.sharedPath) ? "found" : "ABSENT"
        )

        let installed = IconLayout.install()
        NSLog("[SmartisanDeck] installed %ld hook(s)", installed)
        if installed == 0 {
            NSLog("[SmartisanDeck] no targets hooked — wrong SpringBoard build?")
        }
    }

    /// 设置 App 改完值会发跨进程通知，这里让 SpringBoard 重排。
    ///
    /// hook 每次调用都会重读设置，所以只需要触发一次布局，不需要重装钩子。
    @objc public static func reload() {
        let preferences = SmartisanPreferences.load()
        NSLog("[SmartisanDeck] settings changed: grid %ldx%ld scale %.2f radius %.1f",
              preferences.columns, preferences.rows,
              preferences.iconScale, preferences.iconCornerRadius)

        // SBIconController 是主屏的入口对象；-relayout 让所有页面重算。
        guard let cls: AnyClass = NSClassFromString("SBIconController") else { return }
        let sharedSelector = NSSelectorFromString("sharedInstance")
        guard let sharedMethod = class_getClassMethod(cls, sharedSelector) else { return }

        typealias SharedFn = @convention(c) (AnyClass, Selector) -> Unmanaged<AnyObject>?
        guard let controller = unsafeBitCast(method_getImplementation(sharedMethod), to: SharedFn.self)(
            cls, sharedSelector
        )?.takeUnretainedValue() else { return }

        for name in ["relayout", "_relayout"] {
            let selector = NSSelectorFromString(name)
            guard let method = class_getInstanceMethod(type(of: controller), selector) else { continue }
            typealias VoidFn = @convention(c) (AnyObject, Selector) -> Void
            unsafeBitCast(method_getImplementation(method), to: VoidFn.self)(controller, selector)
            return
        }
    }
}
