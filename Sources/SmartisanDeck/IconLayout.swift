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
enum IconLayout {
    private static var installed = false

    /// 返回实际装上的 hook 数量，用于日志。
    @discardableResult
    static func install(_ preferences: SmartisanPreferences) -> Int {
        guard !installed else { return 0 }
        installed = true

        var count = 0
        count += hookColumns(SmartisanBootstrap.gridColumns)
        count += hookRows(SmartisanBootstrap.gridRows)
        count += hookDockHeight(dockEnabled: preferences.dockEnabled, height: SmartisanBootstrap.dockHeight)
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

    // MARK: - 查找

    /// 类或方法缺失时返回 nil，调用方据此记 0。
    private static func instanceMethod(className: String, selector name: String) -> Method? {
        guard let cls = NSClassFromString(className) else { return nil }
        return class_getInstanceMethod(cls, NSSelectorFromString(name))
    }
}
