import Foundation
import ObjectiveC.runtime

@objc(SmartisanBootstrap)
public final class SmartisanBootstrap: NSObject {
    private static let version = "0.5.2"
    private static var started = false
    // Updated and reported on the main queue by Bootstrap.m.
    private static var refreshStatus: UInt32 = 0

    @objc public static func start() {
        guard !started else { return }
        started = true

        let preferences = SmartisanPreferences.load()
        let installed = IconLayout.install()
        NSLog("%@", "[SmartisanDeck] \(version) init: grid \(preferences.columns)x\(preferences.rows), hook mask \(installed)")
    }

    @objc public static func reload() {
        SmartisanPreferences.synchronize()
        refreshStatus = refreshLayout() ? 2 : 1
    }

    @objc public static func diagnosticStatus() -> UInt32 {
        // Observe only; a diagnostic request does not refresh the layout or write settings.
        let current = SmartisanPreferences.read()
        let preferences = current.preferences
        let masks = IconLayout.diagnosticMasks()
        return SDPackDiagnosticStatus(
            UInt32(preferences.columns), UInt32(preferences.rows),
            UInt32((preferences.iconScale * 100).rounded()), UInt32(preferences.iconCornerRadius.rounded()),
            masks.installed, masks.invoked, refreshStatus, current.hasRows ? 1 : 0
        )
    }

    private static func refreshLayout() -> Bool {
        guard let cls: AnyClass = NSClassFromString("SBIconController") else { return false }
        let sharedSelector = NSSelectorFromString("sharedInstance")
        guard let sharedMethod = class_getClassMethod(cls, sharedSelector),
              IconLayout.returnType(of: sharedMethod) == "@" else { return false }

        typealias SharedFn = @convention(c) (AnyClass, Selector) -> Unmanaged<AnyObject>?
        guard let controller = unsafeBitCast(method_getImplementation(sharedMethod), to: SharedFn.self)(
            cls, sharedSelector
        )?.takeUnretainedValue() else { return false }

        for name in ["relayout", "_relayout"] {
            let selector = NSSelectorFromString(name)
            guard let method = class_getInstanceMethod(type(of: controller), selector),
                  IconLayout.returnType(of: method) == "v" else { continue }
            typealias VoidFn = @convention(c) (AnyObject, Selector) -> Void
            unsafeBitCast(method_getImplementation(method), to: VoidFn.self)(controller, selector)
            return true
        }
        return false
    }
}
