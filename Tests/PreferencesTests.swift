import Foundation

// Host test for the settings clamp. Compiled with just Preferences.swift:
//   swiftc Sources/SmartisanDeck/Preferences.swift Tests/PreferencesTests.swift -o /tmp/ptests
// (Preferences.swift touches neither UIKit nor SpringBoard, which is why the
// defaults live in their own file.)

func require(_ condition: @autoclosure () -> Bool, _ message: String) {
    guard condition() else { fatalError("FAIL: \(message)") }
}

let suite = "SmartisanDeckTests-\(UUID())"
let defaults = UserDefaults(suiteName: suite)!
defer { defaults.removePersistentDomain(forName: suite) }

// Nothing stored: the defaults are the 4x5 grid.
let plain = SmartisanPreferences.load()
require(plain.columns == 4 && plain.rows == 5, "defaults must be a 4x5 grid")

// In-range values are taken.
defaults.set(5, forKey: "columns")
require(SmartisanPreferences.load().columns == 5, "stored column count ignored")

// Out-of-range values fall back rather than producing a grid that cannot be
// drawn. A 0-column home screen is a blank screen, not a setting.
defaults.set(0, forKey: "columns")
require(SmartisanPreferences.load().columns == 4, "0 columns must fall back")
defaults.set(99, forKey: "columns")
require(SmartisanPreferences.load().columns == 4, "99 columns must fall back")
defaults.removeObject(forKey: "columns")

// The same for the icon scale, which has a much tighter valid range.
defaults.set(-2.0, forKey: "iconScale")
require(SmartisanPreferences.load().iconScale == 0.6, "negative scale must clamp to the floor")
defaults.set(9.0, forKey: "iconScale")
require(SmartisanPreferences.load().iconScale == 1.0, "huge scale must clamp to the ceiling")
defaults.removeObject(forKey: "iconScale")

print("Preferences tests passed")
