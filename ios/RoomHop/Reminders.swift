import UserNotifications
import WebKit

/// Delivers the leave-time notifications the page works out (src/reminders.js).
/// They are local notifications, so they arrive with the app closed or offline.
final class Reminders: NSObject {
    private let center = UNUserNotificationCenter.current()

    override init() {
        super.init()
        center.delegate = self
    }

    func replaceAll(with list: [[String: Any]]) {
        center.removeAllPendingNotificationRequests()
        for (index, item) in list.enumerated() {
            guard let at = item["at"] as? Double, let title = item["title"] as? String else { continue }
            let delay = at / 1000 - Date().timeIntervalSince1970
            guard delay > 0 else { continue }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = item["body"] as? String ?? ""
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            center.add(UNNotificationRequest(identifier: "leave-\(index)-\(Int(at))", content: content, trigger: trigger))
        }
    }
}

/// allowReminders(): asks for permission the first time, then reports the answer.
extension Reminders: WKScriptMessageHandlerWithReply {
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage, replyHandler: @escaping @MainActor (Any?, String?) -> Void) {
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            DispatchQueue.main.async { replyHandler(granted, nil) }
        }
    }
}

extension Reminders: UNUserNotificationCenterDelegate {
    /// Show them while the app is open too.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }
}
