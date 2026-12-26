import SwiftUI

/// The cell takes the colour of its temperature: cool teal, warm amber, hot red.
enum Palette {
    static let cool = Color(red: 0.09, green: 0.60, blue: 0.68)
    static let warm = Color(red: 0.91, green: 0.58, blue: 0.13)
    static let hot = Color(red: 0.84, green: 0.27, blue: 0.21)
    static let health = Color(red: 0.36, green: 0.42, blue: 0.80)

    static func temperature(_ celsius: Double, warmAt: Double, hotAt: Double) -> Color {
        if celsius >= hotAt { return hot }
        return celsius >= warmAt ? warm : cool
    }
}
