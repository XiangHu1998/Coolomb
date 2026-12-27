import AppKit
import CoolombCore
import SwiftUI

/// Coolomb's own symbols, drawn on a 24 point grid. Each one is an SVG file in Resources/Glyphs.
enum Glyph: String {
    case warm, heat
    case warmCharged = "warm-charged"
    case fastDrain = "fast-drain"
    case lowCharge = "low-charge"
    case highCharge = "high-charge"
    case unplug, ageing, login, process, system

    init(_ kind: BatteryAlert.Kind) {
        self = switch kind {
        case .warm: .warm
        case .overheated: .heat
        case .highChargeHeat: .warmCharged
        case .fastDrain: .fastDrain
        case .lowCharge: .lowCharge
        case .fullForTooLong: .highCharge
        case .chargedEnough: .unplug
        case .fastAging, .weeklyReport: .ageing
        }
    }

    /// A template, so that it takes the colour of the text around it.
    fileprivate var image: NSImage {
        guard let file = Bundle.main.url(forResource: rawValue, withExtension: "svg", subdirectory: "Glyphs"),
              let image = NSImage(contentsOf: file)
        else { return NSImage() }
        image.isTemplate = true
        return image
    }
}

struct GlyphView: View {
    let glyph: Glyph
    let size: CGFloat

    var body: some View {
        Image(nsImage: glyph.image)
            .resizable()
            .renderingMode(.template)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
