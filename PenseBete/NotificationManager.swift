import Foundation
import UserNotifications

final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()
    private let center = UNUserNotificationCenter.current()

    func setup() {
        center.delegate = self
        let done = UNNotificationAction(identifier: "DONE", title: "Fait", options: [])
        let plus = UNNotificationAction(identifier: "PLUS1H", title: "+1 h", options: [])
        let tomorrow = UNNotificationAction(identifier: "TOMORROW", title: "Demain", options: [])
        let category = UNNotificationCategory(identifier: "REMINDER",
                                              actions: [done, plus, tomorrow],
                                              intentIdentifiers: [],
                                              options: [])
        center.setNotificationCategories([category])
    }

    func requestAuthorization() {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    // Notification reçue pendant que l'app est ouverte : on l'affiche quand même.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    // Appui sur la notification ou sur un de ses boutons.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let rid = response.notification.request.content.userInfo["rid"] as? String
        let action = response.actionIdentifier
        DispatchQueue.main.async {
            Store.shared.handle(action: action, id: rid.flatMap { UUID(uuidString: $0) })
            completionHandler()
        }
    }
}
