import UIKit
import ObjectiveC.runtime

// SBIconImageInfo 定义在 include/SBIconImageInfo.h，经桥接头引入。

/// 主屏网格的 hook。
///
/// 每个返回值都在调用时现读设置，而不是安装时捕获：设置改完只要让
/// SpringBoard 重排一次就能生效，不必重新注入。
///
/// 用 IMP 替换而不是 Orion，因为这些返回值不是 `id`：
/// `iconColumnsForCurrentOrientation` 返回 NSUInteger，`dockHeight` 返回
/// CGFloat，而 `@convention(block)` 不支持泛型，每种返回类型各写一个具体
/// 函数比抽象一个泛型 helper 更安全。
///
/// 每个 hook 先检查类和方法的实际存在性：这些私有类在 iOS 15 到 18 之间
/// 有过增删，绑定到不存在的方法会在加载期崩，这里只是跳过。
enum IconLayout {
    private static var installed = false

    @discardableResult
    static func install() -> Int {
        guard !installed else { return 0 }
        installed = true

        var count = 0
        count += hookColumns()
        count += hookRows()
        count += hookDockHeight()
        count += hookIconGeometry()
        return count
    }

    // MARK: - 网格

    private static func hookColumns() -> Int {
        hookUInt(className: "SBIconListView", selector: "iconColumnsForCurrentOrientation") {
            SmartisanPreferences.load().columns
        }
    }

    private static func hookRows() -> Int {
        hookUInt(className: "SBIconListView", selector: "iconRowsForCurrentOrientation") {
            SmartisanPreferences.load().rows
        }
    }

    /// 每次调用都读一次设置。调用频率是布局时而非每帧，读一个 plist 的代价
    /// 可以接受；换成缓存反而会在设置改动后失效。
    private static func hookUInt(className: String, selector name: String, value: @escaping () -> Int) -> Int {
        guard let method = instanceMethod(className: className, selector: name) else { return 0 }
        typealias Fn = @convention(block) (AnyObject) -> UInt
        let block: Fn = { _ in UInt(max(0, value())) }
        method_setImplementation(method, imp_implementationWithBlock(block))
        return 1
    }

    private static func hookDockHeight() -> Int {
        guard let method = instanceMethod(className: "SBDockView", selector: "dockHeight") else { return 0 }
        typealias Fn = @convention(block) (AnyObject) -> CGFloat
        let block: Fn = { _ in
            let preferences = SmartisanPreferences.load()
            return preferences.dockEnabled ? preferences.dockHeight : 0
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
        return 1
    }

    /// 图标尺寸与圆角。
    ///
    /// 取原实现的 `SBIconImageInfo` 再缩放，而不是写死尺寸：不同机型、不同
    /// 图标尺寸类（SF Symbols、小组件）的基准尺寸都不一样，写死会让其中一类
    /// 错位。
    private static func hookIconGeometry() -> Int {
        guard let cls = NSClassFromString("SBIconListView") else { return 0 }
        let selector = NSSelectorFromString("iconImageInfo")
        guard let method = class_getInstanceMethod(cls, selector) else { return 0 }

        // 先抓到原实现，再替换。替换之后 class_getMethodImplementation 返回
        // 的是我们自己，用它当 "原实现" 会递归到栈溢出。
        let original = method_getImplementation(method)

        typealias Fn = @convention(block) (AnyObject) -> SBIconImageInfo
        let block: Fn = { instance in
            typealias Orig = @convention(c) (AnyObject, Selector) -> SBIconImageInfo
            let preferences = SmartisanPreferences.load()

            var info = unsafeBitCast(original, to: Orig.self)(instance, selector)
            info.size = CGSize(
                width: info.size.width * preferences.iconScale,
                height: info.size.height * preferences.iconScale
            )
            info.continuousCornerRadius = preferences.iconCornerRadius
            return info
        }

        class_replaceMethod(cls, selector, imp_implementationWithBlock(block), "@@:")
        return 1
    }

    // MARK: - 查找

    private static func instanceMethod(className: String, selector name: String) -> Method? {
        guard let cls = NSClassFromString(className) else { return nil }
        return class_getInstanceMethod(cls, NSSelectorFromString(name))
    }
}
