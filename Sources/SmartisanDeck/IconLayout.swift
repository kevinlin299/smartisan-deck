import UIKit
import ObjectiveC.runtime

/// Hook targets for the home-screen grid.
///
/// These are runtime swizzles rather than static hooks. `SBIconListView` and
/// `SBDockView` are private SpringBoard classes whose method signatures drift
/// between iOS releases; a static hook bound to the wrong signature traps at
/// load time, which on a device we cannot test means a bootloop. Resolving the
/// class and selector first turns "method not here" into a no-op.
///
/// Every block below is typed to the *actual* signature, not to `Any`:
/// `imp_implementationWithBlock` copies the block's calling convention
/// verbatim, so a block returning a boxed value for a method declared to
/// return NSUInteger would hand SpringBoard a pointer where it expects a
/// count.
enum IconLayout {
    private static var installed = false

    /// Returns the number of hooks actually installed, for logging.
    @discardableResult
    static func install(_ preferences: SmartisanPreferences) -> Int {
        guard !installed else { return 0 }
        installed = true

        var count = 0
        count += hookColumns(preferences.columns)
        count += hookRows(preferences.rows)
        count += hookDockHeight(preferences)
        return count
    }

    // MARK: - Grid

    /// `SBIconListView` is one page of icons; its column count decides the
    /// grid. NSUInteger in and out on every iOS version this targets.
    private static func hookColumns(_ columns: Int) -> Int {
        swizzle(
            className: "SBIconListView",
            selector: "iconColumnsForCurrentOrientation",
            replacement: { _, _ -> UInt in UInt(columns) }
        )
    }

    private static func hookRows(_ rows: Int) -> Int {
        swizzle(
            className: "SBIconListView",
            selector: "iconRowsForCurrentOrientation",
            replacement: { _, _ -> UInt in UInt(rows) }
        )
    }

    private static func hookDockHeight(_ preferences: SmartisanPreferences) -> Int {
        guard preferences.dockEnabled else { return 0 }
        let height = preferences.dockHeight
        return swizzle(
            className: "SBDockView",
            selector: "dockHeight",
            replacement: { _, _ -> CGFloat in height }
        )
    }

    // MARK: - Swizzling

    /// Replaces an instance method returning `T`.
    ///
    /// Returns 1 when the hook went in and 0 when the class or method is not
    /// present on this build.
    @discardableResult
    private static func swizzle<T>(
        className: String,
        selector name: String,
        replacement: @escaping (AnyObject, Selector) -> T
    ) -> Int {
        guard let cls = NSClassFromString(className),
              let method = class_getInstanceMethod(cls, NSSelectorFromString(name)) else {
            return 0
        }

        typealias Block = @convention(block) (AnyObject) -> T
        let block: Block = { [selector = NSSelectorFromString(name)] instance in
            replacement(instance, selector)
        }

        // imp_implementationWithBlock copies the block to the heap; its
        // lifetime is not tied to this scope.
        method_setImplementation(method, imp_implementationWithBlock(block))
        return 1
    }
}
