import AppKit
import CoolombCore
import SwiftUI

/// Coolomb's own battery: its level, a bolt while charging, a plug while plugged in without charging,
/// and a dot when there is an alert to read. Drawn in code, so it is sharp at any size.
struct BatteryIcon {
    static let size = CGSize(width: 27, height: 14)

    let level: Double
    let powerState: PowerState
    var hasAlert = false

    init(reading: BatteryReading?, hasAlert: Bool = false) {
        level = min(max(Double(reading?.chargePercent ?? 0) / 100, 0), 1)
        powerState = reading?.powerState ?? .onBattery
        self.hasAlert = hasAlert
    }

    /// Without a colour the image is a template, which macOS paints to suit the menu bar.
    func menuBarImage(color: NSColor?) -> NSImage {
        let image = NSImage(size: Self.size, flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let paint = (color ?? .black).cgColor
            draw(in: context, color: paint, levelColor: paint)
            return true
        }
        image.isTemplate = color == nil
        return image
    }

    /// Expects a context whose origin is at the top left, `size` points large.
    func draw(in context: CGContext, color: CGColor, levelColor: CGColor) {
        // In a layer of its own, clearing around a badge leaves what is behind the icon alone.
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        defer { context.endTransparencyLayer() }
        drawCase(in: context, color: color)
        drawLevel(in: context, color: levelColor, badgeColor: color)
        if let badge { stamp(badge, in: context, color: color, gap: 1.2) }
        if hasAlert { stamp(Self.dot, in: context, color: color, gap: 1.2) }
    }

    private func drawCase(in context: CGContext, color: CGColor) {
        context.saveGState()
        context.setAlpha(0.5)
        context.setStrokeColor(color)
        context.setFillColor(color)
        context.setLineWidth(1)
        context.addPath(Self.rounded(CGRect(x: 0.5, y: 1.5, width: 23, height: 11), radius: 3.5))
        context.strokePath()
        context.addPath(Self.terminal)
        context.fillPath()
        context.restoreGState()
    }

    private func drawLevel(in context: CGContext, color: CGColor, badgeColor: CGColor) {
        let full = CGRect(x: 2, y: 3, width: 20, height: 8)
        context.saveGState()
        // Paler under a badge of the same colour, so the bolt or plug stands out at menu bar size.
        context.setAlpha(badge == nil || color != badgeColor ? 1 : 0.5)
        context.clip(to: CGRect(x: full.minX, y: full.minY, width: max(full.width * level, 2), height: full.height))
        context.setFillColor(color)
        context.addPath(Self.rounded(full, radius: 2.1))
        context.fillPath()
        context.restoreGState()
    }

    /// Fills a shape after clearing a gap around it.
    private func stamp(_ path: CGPath, in context: CGContext, color: CGColor, gap: CGFloat) {
        context.saveGState()
        context.setBlendMode(.clear)
        context.setLineWidth(gap * 2)
        context.setLineJoin(.round)
        context.addPath(path)
        context.drawPath(using: .fillStroke)
        context.restoreGState()
        context.setFillColor(color)
        context.addPath(path)
        context.fillPath()
    }

    private var badge: CGPath? {
        switch powerState {
        case .onBattery: nil
        case .charging: Self.bolt
        case .pluggedIn: Self.plug
        }
    }

    /// Far enough left to leave the terminal whole.
    private static let dot = CGPath(ellipseIn: CGRect(x: 19.5, y: 0.2, width: 5, height: 5), transform: nil)

    private static let bolt: CGPath = {
        let path = CGMutablePath()
        path.addLines(between: [
            CGPoint(x: 13.9, y: 0.2), CGPoint(x: 7.4, y: 8), CGPoint(x: 11.3, y: 8),
            CGPoint(x: 10.1, y: 13.8), CGPoint(x: 16.6, y: 6), CGPoint(x: 12.7, y: 6)
        ])
        path.closeSubpath()
        return path
    }()

    /// One outline, prongs up and cord down: overlapping shapes would show seams when cleared around.
    /// Narrow enough that a level of 80%, the usual charge limit, still shows on its right.
    private static let plug: CGPath = {
        let path = CGMutablePath()
        path.addLines(between: [
            CGPoint(x: 11.3, y: 10), CGPoint(x: 11.3, y: 12.8), CGPoint(x: 12.7, y: 12.8), CGPoint(x: 12.7, y: 10)
        ])
        path.addQuadCurve(to: CGPoint(x: 15, y: 6.9), control: CGPoint(x: 15, y: 10))
        for point in [
            CGPoint(x: 15, y: 4.4), CGPoint(x: 14.1, y: 4.4), CGPoint(x: 14.1, y: 1.4), CGPoint(x: 12.8, y: 1.4),
            CGPoint(x: 12.8, y: 4.4), CGPoint(x: 11.2, y: 4.4), CGPoint(x: 11.2, y: 1.4), CGPoint(x: 9.9, y: 1.4),
            CGPoint(x: 9.9, y: 4.4), CGPoint(x: 9, y: 4.4), CGPoint(x: 9, y: 6.9)
        ] {
            path.addLine(to: point)
        }
        path.addQuadCurve(to: CGPoint(x: 11.3, y: 10), control: CGPoint(x: 9, y: 10))
        path.closeSubpath()
        return path
    }()

    private static let terminal: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 25, y: 5.2))
        path.addQuadCurve(to: CGPoint(x: 25, y: 8.8), control: CGPoint(x: 27.4, y: 7))
        path.closeSubpath()
        return path
    }()

    private static func rounded(_ rect: CGRect, radius: CGFloat) -> CGPath {
        CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }
}

/// The same battery inside the window, with a green level while charging.
struct BatteryIconView: View {
    let reading: BatteryReading
    var scale: CGFloat = 1.5
    @Environment(\.self) private var environment

    var body: some View {
        Canvas { context, _ in
            context.withCGContext { graphics in
                graphics.scaleBy(x: scale, y: scale)
                let color = Color.primary.resolve(in: environment).cgColor
                let level = reading.isCharging ? Palette.charge.resolve(in: environment).cgColor : color
                BatteryIcon(reading: reading).draw(in: graphics, color: color, levelColor: level)
            }
        }
        .frame(width: BatteryIcon.size.width * scale, height: BatteryIcon.size.height * scale)
        .accessibilityHidden(true)
    }
}
