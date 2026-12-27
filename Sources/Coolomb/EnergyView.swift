import AppKit
import CoolombCore
import SwiftUI

/// What uses the most energy now, with a button to end each app or process.
struct EnergyView: View {
    let model: EnergyModel
    private static let rowCount = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Using Most Energy")
                Spacer()
                Text("CPU, Per Hour").font(.subheadline).foregroundStyle(.secondary)
                    .help(Text("Energy the CPU uses for each app in an hour at the current rate, averaged over up to 30 seconds. Graphics and the screen are not included, so games and video can use far more. macOS does not share figures for its protected processes."))
            }
            if let consumers = model.consumers {
                if consumers.isEmpty {
                    note("Nothing is using much energy.")
                }
                ForEach(consumers.prefix(Self.rowCount)) { EnergyRow(consumer: $0, model: model) }
            } else {
                // As tall as the list, so the window does not jump when the figures arrive.
                note("Measuring…").frame(maxWidth: .infinity, minHeight: 134)
            }
        }
        .grouped()
        .onHover { model.isPointerInside = $0 }
        .onDisappear { model.isPointerInside = false }
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.subheadline).foregroundStyle(.secondary)
    }
}

private struct EnergyRow: View {
    let consumer: EnergyConsumer
    let model: EnergyModel

    var body: some View {
        HStack(spacing: 8) {
            icon.frame(width: 18, height: 18).accessibilityHidden(true)
            Text(consumer.name).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 4)
            controls
        }
        .frame(height: 22)
    }

    @ViewBuilder
    private var icon: some View {
        if let appPath = consumer.appPath {
            Image(nsImage: NSWorkspace.shared.icon(forFile: appPath)).resizable()
        } else {
            GlyphView(glyph: consumer.canQuit ? .process : .system, size: 18).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var controls: some View {
        switch model.stages[consumer.id] {
        case nil:
            Text("\(amount) mWh").foregroundStyle(.secondary).monospacedDigit()
            closeButton
        case .confirming:
            choice("End Process")
        case .quitting:
            Text("Quitting…").font(.subheadline).foregroundStyle(.secondary)
            ProgressView().controlSize(.mini)
        case .refused:
            choice("Force Quit")
                .help(Text("It is still open. Forcing it to quit loses unsaved work."))
        }
    }

    private var amount: String {
        consumer.milliwatts < 1 ? "<" + DisplayFormat.number(1) : DisplayFormat.number(consumer.milliwatts)
    }

    private func choice(_ action: LocalizedStringKey) -> some View {
        HStack(spacing: 6) {
            Button("Cancel") { model.cancelQuit(consumer) }
            Button(action, role: .destructive) { model.quit(consumer) }.tint(Palette.hot)
        }
        .controlSize(.small)
    }

    @ViewBuilder
    private var closeButton: some View {
        if consumer.canQuit {
            Button { model.quit(consumer) } label: {
                Image(systemName: "xmark.circle.fill").frame(width: 18, height: 18).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help(Text("Quit \(consumer.name)"))
            .accessibilityLabel(Text("Quit \(consumer.name)"))
        } else {
            // Keeps the figures in one column.
            Color.clear.frame(width: 18, height: 18)
                .help(Text("macOS needs this, so it cannot be ended here."))
        }
    }
}
