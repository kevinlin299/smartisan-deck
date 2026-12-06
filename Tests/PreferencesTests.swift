import Foundation

@main
struct PreferencesTests {
    static func main() {
        func decode(_ values: [String: NSNumber]) -> SmartisanPreferences {
            SmartisanPreferences.decode { values[$0] }
        }

        let defaults = decode([:])
        precondition(defaults.columns == 4 && defaults.rows == 5 && defaults.iconScale == 0.88)

        let saved = decode(["columns": 5, "rows": 6, "iconScale": 0.78, "dockHeight": 132, "iconCornerRadius": 32])
        precondition(saved.columns == 5 && saved.rows == 6 && saved.iconScale == 0.78)
        precondition(saved.dockHeight == 132 && saved.iconCornerRadius == 32)

        let invalid = decode([
            "columns": NSNumber(value: Double.greatestFiniteMagnitude),
            "rows": NSNumber(value: Double.nan), "iconScale": NSNumber(value: Double.infinity)
        ])
        precondition(invalid.columns == 4 && invalid.rows == 5 && invalid.iconScale == 0.88)
        precondition(decode(["iconScale": -2]).iconScale == 0.6)
        precondition(decode(["iconScale": 9]).iconScale == 1.0)
        print("Preferences tests passed")
    }
}
