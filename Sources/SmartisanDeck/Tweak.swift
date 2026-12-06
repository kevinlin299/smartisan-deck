import Foundation

@objc(SmartisanBootstrap)
public final class SmartisanBootstrap: NSObject {
    private static let version = "0.5.4"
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
        refreshStatus = IconLayout.requestRefresh()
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
}
