import AppKit
import SwiftUI

extension View {
    /// Runs the action while the window is on screen, and cancels it when the window closes.
    /// The menu window only hides, so its views never disappear and a plain `task` would run on.
    func taskWhileVisible(_ action: @escaping @MainActor () async -> Void) -> some View {
        modifier(TaskWhileVisible(action: action))
    }
}

private struct TaskWhileVisible: ViewModifier {
    let action: @MainActor () async -> Void
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .background(WindowVisibility { isVisible = $0 })
            .task(id: isVisible) {
                if isVisible { await action() }
            }
    }
}

private struct WindowVisibility: NSViewRepresentable {
    let onChange: @MainActor (Bool) -> Void

    func makeNSView(context: Context) -> VisibilityView { VisibilityView(onChange: onChange) }
    func updateNSView(_ view: VisibilityView, context: Context) {}
}

private final class VisibilityView: NSView {
    private let onChange: @MainActor (Bool) -> Void

    init(onChange: @escaping @MainActor (Bool) -> Void) {
        self.onChange = onChange
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        center.removeObserver(self)
        guard let window else { return }
        center.addObserver(
            self, selector: #selector(visibilityChanged),
            name: NSWindow.didChangeOcclusionStateNotification, object: window
        )
        visibilityChanged()
    }

    @objc private func visibilityChanged() {
        let isVisible = window?.occlusionState.contains(.visible) ?? false
        // Not during a view update, where SwiftUI ignores changes of state.
        Task { @MainActor in onChange(isVisible) }
    }
}
