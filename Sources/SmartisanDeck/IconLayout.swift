import UIKit
import ObjectiveC.runtime

/// Hook targets for the home-screen grid.
///
/// Everything here is a *method* hook installed at runtime against the class
/// SpringBoard actually has, rather than an Orion hook with a static target.
/// The reason is version drift: `iconColumnsForCurrentOrientation` and friends
/// exist on iOS 15 through 18 but with changing return types, and a static
/// hook on the wrong signature traps at load. Resolving the class and the
/// selector first, then swizzling, means a missing method is a no-op instead
/// of a crash on a device we cannot test.
enum IconLayout {
    private static var installed = false

    /// Returns the number of hooks actually installed, for logging.
    @discardableResult
    static func install(_ preferences: SmartisanPreferences) -> Int {
        guard !installed else { return 0 }
        installed = true

        var count = 0
        count += hookColumns(preferences)
        count += hookRows(preferences)
        count += hookDockHeight(preferences)
        return count
    }

    // MARK: - Grid

    /// `SBIconListView` is the page of icons. Its columns/rows are what make
    /// the home screen a 4x5 grid instead of the stock 4x6.
    private static func hookColumns(_ preferences: SmartisanPreferences) -> Int {
        swizzle(
            className: "SBIconListView",
            selector: NSSelectorFromString("iconColumnsForCurrentOrientation")
        ) { original, self_, _ in
            // The original returns NSUInteger; read it through the IMP so a
            // signature change shows up as a wrong number rather than a trap.
            typealias Original = @convention(c) (AnyObject, Selector) -> UInt
            let stock = unsafeBitCast(original, to: Original.self)(self_, NSSelectorFromString("iconColumnsForCurrentOrientation"))
            _ = stock
            return UInt(preferences.columns)
        }
    }

    private static func hookRows(_ preferences: SmartisanPreferences) -> Int {
        swizzle(
            className: "SBIconListView",
            selector: NSSelectorFromString("iconRowsForCurrentOrientation")
        ) { _, _, _ in
            return UInt(preferences.rows)
        }
    }

    private static func hookDockHeight(_ preferences: SmartisanPreferences) -> Int {
        guard preferences.dockEnabled else { return 0 }
        return swizzle(
            className: "SBDockView",
            selector: NSSelectorFromString("dockHeight")
        ) { _, _, _ in
            return CGFloat(preferences.dockHeight)
        }
    }

    // MARK: - Swizzling

    /// Replaces a method with `body`, where `body` receives the original IMP.
    ///
    /// Returns 0 when the class or method is absent, which is the normal case
    /// for anything not present on the running iOS version.
    @discardableResult
    private static func swizzle(
        className: String,
        selector: Selector,
        body: @escaping (IMP, AnyObject, Selector) -> Any
    ) -> Int {
        guard let cls = NSClassFromString(className),
              let method = class_getInstanceMethod(cls, selector) else {
            return 0
        }

        let original = method_getImplementation(method)
        let block: @convention(block) (AnyObject) -> Any = { self_ in
            body(original, self_, selector)
        }

        // The block is copied out of the stack by imp_implementationWithBlock,
        // so its lifetime is not tied to this call.
        let imp = imp_implementationWithBlock(block)
        method_setImplementation(method, imp)
        return 1
    }
}
