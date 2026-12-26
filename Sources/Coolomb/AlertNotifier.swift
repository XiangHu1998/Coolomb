import CoolombCore
import Foundation
import UserNotifications

struct AlertNotifier {
    /// Notifications need an app bundle; `swift run` has none.
    private var center: UNUserNotificationCenter? {
        Bundle.main.bundleIdentifier == nil ? nil : .current()
    }

    func requestPermission() {
        center?.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func deliver(_ alert: BatteryAlert) {
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.message
        content.sound = .default
        center?.add(UNNotificationRequest(identifier: alert.kind.rawValue, content: content, trigger: nil))
    }
}
