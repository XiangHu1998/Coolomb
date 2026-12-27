import CoolombCore
import SwiftUI

/// What strained the battery over the last seven days.
struct WearReportView: View {
    let report: WearReport

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            strain(
                "At \(DisplayFormat.celsius(WearReport.warmCelsius, fractionDigits: 0)) or warmer",
                time: report.warmTime, share: report.warmShare, color: Palette.warm
            )
            strain(
                "Above \(DisplayFormat.percent(Double(WearReport.highChargePercent))) charge",
                time: report.highChargeTime, share: report.highChargeShare, color: Palette.charge
            )
            VStack(alignment: .leading, spacing: 4) {
                Text(report.advice)
                Text("Last 7 days, while the Mac was awake.").foregroundStyle(.secondary)
            }
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 156, alignment: .topLeading)
    }

    private func strain(_ name: LocalizedStringKey, time: TimeInterval, share: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(name)
                Spacer()
                Text(DisplayFormat.percent(share * 100)).fontWeight(.semibold)
                Text(Duration.seconds(time).formatted(.units(allowed: [.hours, .minutes], width: .narrow, maximumUnitCount: 1)))
                    .foregroundStyle(.secondary)
            }
            .monospacedDigit()
            ProgressView(value: share).tint(color).accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}
