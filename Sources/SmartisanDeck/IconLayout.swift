import UIKit
import ObjectiveC.runtime

/// Existing SpringBoard hooks. Skip any method whose ABI doesn't match the
/// replacement; having a selector in a binary does not establish its signature.
enum IconLayout {
    private static let lock = NSLock()
    private static var installed: UInt32 = 0
    private static var invoked: UInt32 = 0

    static func install() -> UInt32 {
        var mask: UInt32 = 0
        if hookUInt(selector: "iconColumnsForCurrentOrientation", flag: UInt32(SD_HOOK_COLUMNS), value: { $0.columns }) {
            mask |= UInt32(SD_HOOK_COLUMNS)
        }
        if hookUInt(selector: "iconRowsForCurrentOrientation", flag: UInt32(SD_HOOK_ROWS), value: { $0.rows }) {
            mask |= UInt32(SD_HOOK_ROWS)
        }
        if hookDockHeight() { mask |= UInt32(SD_HOOK_DOCK) }
        if hookIconGeometry() { mask |= UInt32(SD_HOOK_ICON) }
        lock.lock()
        installed = mask
        lock.unlock()
        return mask
    }

    static func diagnosticMasks() -> (installed: UInt32, invoked: UInt32) {
        lock.lock()
        defer { lock.unlock() }
        return (installed, invoked)
    }

    private static func recordInvocation(_ flag: UInt32) {
        lock.lock()
        invoked |= flag
        lock.unlock()
    }

    private static func hookUInt(selector name: String, flag: UInt32,
                                 value: @escaping (SmartisanPreferences) -> Int) -> Bool {
        guard let cls: AnyClass = NSClassFromString("SBIconListView") else { return false }
        let selector = NSSelectorFromString(name)
        guard let method = class_getInstanceMethod(cls, selector),
              let type = returnType(of: method), type == "Q" || type == "q" else { return false }
        let block: @convention(block) (AnyObject) -> UInt = { _ in
            recordInvocation(flag)
            return UInt(value(SmartisanPreferences.load()))
        }
        replace(cls, selector, method: method, block: block)
        return true
    }

    private static func hookDockHeight() -> Bool {
        guard let cls: AnyClass = NSClassFromString("SBDockView") else { return false }
        let selector = NSSelectorFromString("dockHeight")
        guard let method = class_getInstanceMethod(cls, selector), returnType(of: method) == "d" else { return false }
        let block: @convention(block) (AnyObject) -> CGFloat = { _ in
            recordInvocation(UInt32(SD_HOOK_DOCK))
            let preferences = SmartisanPreferences.load()
            return preferences.dockEnabled ? preferences.dockHeight : 0
        }
        replace(cls, selector, method: method, block: block)
        return true
    }

    private static func hookIconGeometry() -> Bool {
        guard let cls: AnyClass = NSClassFromString("SBIconListView") else { return false }
        let selector = NSSelectorFromString("iconImageInfo")
        guard let method = class_getInstanceMethod(cls, selector),
              let type = returnType(of: method), type.hasPrefix("{"), type.hasSuffix("={CGSize=dd}dd}")
        else { return false }
        let original = method_getImplementation(method)
        let block: @convention(block) (AnyObject) -> SBIconImageInfo = { instance in
            typealias Original = @convention(c) (AnyObject, Selector) -> SBIconImageInfo
            recordInvocation(UInt32(SD_HOOK_ICON))
            let preferences = SmartisanPreferences.load()
            var info = unsafeBitCast(original, to: Original.self)(instance, selector)
            info.size.width *= preferences.iconScale
            info.size.height *= preferences.iconScale
            info.continuousCornerRadius = preferences.iconCornerRadius
            return info
        }
        replace(cls, selector, method: method, block: block)
        return true
    }

    static func returnType(of method: Method) -> String? {
        // Methods in use here take only self and _cmd.
        guard method_getNumberOfArguments(method) == 2 else { return nil }
        let copiedType: UnsafeMutablePointer<CChar>? = method_copyReturnType(method)
        guard let type = copiedType else { return nil }
        defer { free(type) }
        return String(cString: type)
    }

    private static func replace(_ cls: AnyClass, _ selector: Selector, method: Method, block: Any) {
        // Keep the actual type encoding and don't overwrite a superclass Method.
        class_replaceMethod(cls, selector, imp_implementationWithBlock(block), method_getTypeEncoding(method))
    }
}
