import CoolombCore
import SwiftUI

/// The battery drawn at its original size. The hatched end is capacity that has worn away,
/// so a full charge visibly stops short of the edge.
struct CellView: View {
    let chargePercent: Int
    let maximumCapacityPercent: Double
    let isCharging: Bool
    let color: Color

    private static let height: CGFloat = 76
    private static let radius: CGFloat = 16

    var body: some View {
        HStack(spacing: 3) {
            GeometryReader { geometry in
                let usable = geometry.size.width * min(1, maximumCapacityPercent / 100)
                let charged = usable * Double(chargePercent) / 100
                ZStack(alignment: .leading) {
                    Rectangle().fill(color.opacity(0.14))
                    Rectangle()
                        .fill(LinearGradient(colors: [color.opacity(0.85), color], startPoint: .top, endPoint: .bottom))
                        .frame(width: charged)
                    if usable < geometry.size.width {
                        WornCapacity()
                            .frame(width: geometry.size.width - usable)
                            .offset(x: usable)
                    }
                    chargeLabel(chargedWidth: charged)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                    .strokeBorder(.primary.opacity(0.14))
            }
            Capsule().fill(.primary.opacity(0.22)).frame(width: 4, height: 26)
        }
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Battery at \(chargeText), maximum capacity \(capacityText)"))
    }

    /// White where the charge lies beneath it, normal text colour where it does not.
    private func chargeLabel(chargedWidth: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            label.foregroundStyle(.primary)
            label.foregroundStyle(.white)
                .mask(alignment: .leading) { Rectangle().frame(width: chargedWidth) }
        }
    }

    private var label: some View {
        HStack(spacing: 6) {
            Text(chargeText)
                .font(.system(size: 38, weight: .semibold, design: .rounded))
                .monospacedDigit()
            if isCharging {
                Image(systemName: "bolt.fill").font(.title2)
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var chargeText: String { DisplayFormat.percent(Double(chargePercent)) }
    private var capacityText: String { DisplayFormat.percent(maximumCapacityPercent) }
}

private struct WornCapacity: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.primary.opacity(0.05)))
            var stripes = Path()
            for x in stride(from: -size.height, to: size.width, by: 7) {
                stripes.move(to: CGPoint(x: x, y: size.height))
                stripes.addLine(to: CGPoint(x: x + size.height, y: 0))
            }
            context.stroke(stripes, with: .color(.primary.opacity(0.20)), lineWidth: 1)
        }
    }
}
