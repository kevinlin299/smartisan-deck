import UIKit
import Darwin

/// One-shot bootstrap. SpringBoard reloads this dylib on respring, so every
/// launch is a fresh process and no state has to survive.
final class SmartisanDeck {
    static let shared = SmartisanDeck()
    static let version = "0.1.0"

    private var preferences = SmartisanPreferences.default

    private init() {}

    func start() {
        preferences = SmartisanPreferences.load()

        let installed = IconLayout.install(preferences)
        log("[INIT] grid \(preferences.columns)x\(preferences.rows), installed \(installed) hook(s)")
        if installed == 0 {
            log("[INIT] no hook targets found — is this SpringBoard, and is it iOS 15?")
        }
    }

    /// Logs to the system log, which is what Console.app and `idevicesyslog`
    /// read. A settings-driven tweak that silently does nothing is
    /// indistinguishable from one that failed to load, so this stays on.
    func log(_ message: String) {
        NSLog("[SmartisanDeck] %@", message)
    }
}

// Constructor. Runs before SpringBoard builds its UI, which is when the layout
// classes need to already be swizzled.
private let bootstrap: Void = {
    SmartisanDeck.shared.start()
}()

__attribute__((constructor))
static void smartisanDeckInit(void) {
    _ = bootstrap
}
