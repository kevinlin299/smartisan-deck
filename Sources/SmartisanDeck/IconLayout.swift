import UIKit
import ObjectiveC.runtime

/// 主屏网格的 hook。
///
/// 用 IMP 替换而不是 Orion，因为这里的返回值不是 `id`：
/// `iconColumnsForCurrentOrientation` 返回 NSUInteger，`dockHeight` 返回
/// CGFloat。`imp_implementationWithBlock` 会原样复制 block 的调用约定，
/// 而 `@convention(block)` 不支持泛型，所以每种返回类型各写一个具体函数
/// 比抽象出一个共享的泛型 helper 更安全。
///
/// 每个 hook 先检查类和方法的实际存在性：iOS 15 到 18 之间这些私有类
/// 有过增删，静态绑定到不存在的方法会在加载期直接崩，而这里只是跳过。
/// SpringBoard's per-icon geometry. The layout is fixed by Apple in this
/// order on iOS 15 through 18; the corner radius is what gives the square
/// Smartisan-style icon instead of the stock rounded square.
struct SBIconImageInfo {
    var size: CGSize
    var scale: CGFloat
    var continuousCornerRadius: CGFloat
}

enum IconLayout {
    private static var installed = false
    /// Kept so the icon-scale hook can ask for the stock geometry and scale it,
    /// rather than guessing every screen's icon size.
    private static var originalIconImageInfo: IMP?

    /// 返回实际装上的 hook 数量，用于日志。
    @discardableResult
    static func install(_ preferences: SmartisanPreferences) -> Int {
        guard !installed else { return 0 }
        installed = true

        var count = 0
        count += hookColumns(SmartisanBootstrap.gridColumns)
        count += hookRows(SmartisanBootstrap.gridRows)
        count += hookDockHeight(dockEnabled: preferences.dockEnabled, height: SmartisanBootstrap.dockHeight)
        count += hookIconGeometry(
            scale: SmartisanBootstrap.iconScale,
            cornerRadius: SmartisanBootstrap.iconCornerRadius
        )
        return count
    }

    // MARK: - 网格

    /// SBIconListView 是一页图标，列数决定网格宽度。
    private static func hookColumns(_ columns: Int) -> Int {
        let name = "iconColumnsForCurrentOrientation"
        guard let method = instanceMethod(className: "SBIconListView", selector: name) else { return 0 }
        typealias Fn = @convention(block) (AnyObject) -> UInt
        let block: Fn = { _ in UInt(columns) }
        method_setImplementation(method, imp_implementationWithBlock(block))
        return 1
    }

    private static func hookRows(_ rows: Int) -> Int {
        let name = "iconRowsForCurrentOrientation"
        guard let method = instanceMethod(className: "SBIconListView", selector: name) else { return 0 }
        typealias Fn = @convention(block) (AnyObject) -> UInt
        let block: Fn = { _ in UInt(rows) }
        method_setImplementation(method, imp_implementationWithBlock(block))
        return 1
    }

    private static func hookDockHeight(dockEnabled: Bool, height: CGFloat) -> Int {
        guard dockEnabled else { return 0 }
        guard let method = instanceMethod(className: "SBDockView", selector: "dockHeight") else { return 0 }
        typealias Fn = @convention(block) (AnyObject) -> CGFloat
        let block: Fn = { _ in height }
        method_setImplementation(method, imp_implementationWithBlock(block))
        return 1
    }

    /// 图标尺寸与圆角。
    ///
    /// 取原实现的 `SBIconImageInfo` 再缩放，而不是写死尺寸：不同机型、不同
    /// 图标尺寸类（SF Symbols、小组件）的基准尺寸都不一样，写死会让其中一类
    /// 错位。
    private static func hookIconGeometry(scale: CGFloat, cornerRadius: CGFloat) -> Int {
        guard let method = instanceMethod(className: "SBIconListView", selector: "iconImageInfo") else { return 0 }
        let selector = NSSelectorFromString("iconImageInfo")
        let original = method_getImplementation(method)
        originalIconImageInfo = original

        typealias Fn = @convention(block) (AnyObject) -> SBIconImageInfo
        let block: Fn = { instance in
            typealias Orig = @convention(c) (AnyObject, Selector) -> SBIconImageInfo
            guard let imp = originalIconImageInfo else {
                return SBIconImageInfo(size: .zero, scale: 0, continuousCornerRadius: 0)
            }
            var info = unsafeBitCast(imp, to: Orig.self)(instance, selector)
            info.size = CGSize(width: info.size.width * scale, height: info.size.height * scale)
            info.continuousCornerRadius = cornerRadius
            return info
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
        return 1
    }

    // MARK: - 查找

    /// 类或方法缺失时返回 nil，调用方据此记 0。
    private static func instanceMethod(className: String, selector name: String) -> Method? {
        guard let cls = NSClassFromString(className) else { return nil }
        return class_getInstanceMethod(cls, NSSelectorFromString(name))
    }
}
