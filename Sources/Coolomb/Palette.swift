import SwiftUI

/// System colours, so the app follows light, dark and increased contrast like the rest of macOS.
enum Palette {
    static let charge = Color.green
    static let health = Color.indigo
    static let warm = Color.orange
    static let hot = Color.red

    static func temperature(_ celsius: Double, warmAt: Double, hotAt: Double) -> Color {
        if celsius >= hotAt { return hot }
        return celsius >= warmAt ? warm : .blue
    }
}

extension View {
    /// The inset group used in System Settings and Control Centre.
    func grouped(tint: Color = .primary, opacity: Double = 0.05) -> some View {
        padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(tint.opacity(opacity), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
