import Foundation
import UserNotifications

// Stocke les rappels, les réglages, et programme les vraies notifications iOS.
final class Store: ObservableObject {
    static let shared = Store()

    @Published var items: [Reminder] = []
    @Published var settings = AppSettings() {
        didSet { if ready { commit() } }
    }

    private let itemsKey = "pb.items"
    private let settingsKey = "pb.settings"
    private let center = UNUserNotificationCenter.current()
    private let maxPending = 60
    private let repeats = 6
    private var ready = false

    private init() {
        load()
        ready = true
    }

    private func load() {
        if let d = UserDefaults.standard.data(forKey: itemsKey),
           let v = try? JSONDecoder().decode([Reminder].self, from: d) {
            items = v
        }
        if let d = UserDefaults.standard.data(forKey: settingsKey),
           let v = try? JSONDecoder().decode(AppSettings.self, from: d) {
            settings = v
        }
    }

    func commit() {
        if let d = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(d, forKey: itemsKey)
        }
        if let d = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(d, forKey: settingsKey)
        }
        rescheduleAll()
    }

    // MARK: Actions

    func add(title: String, due: Date) {
        items.append(Reminder(title: title, due: due))
        commit()
    }

    func toggle(_ r: Reminder) {
        guard let i = items.firstIndex(where: { $0.id == r.id }) else { return }
        items[i].done.toggle()
        if items[i].done { clearDelivered(r.id) }
        commit()
    }

    // +1 h repousse (à partir de maintenant si le rappel est en retard), −1 h avance.
    func shift(_ r: Reminder, hours: Int) {
        guard let i = items.firstIndex(where: { $0.id == r.id }) else { return }
        if hours > 0 {
            items[i].due = max(items[i].due, Date()).addingTimeInterval(3600)
        } else {
            items[i].due = items[i].due.addingTimeInterval(-3600)
        }
        clearDelivered(r.id)
        commit()
    }

    func delete(_ r: Reminder) {
        items.removeAll { $0.id == r.id }
        clearDelivered(r.id)
        commit()
    }

    func clearDone() {
        items.removeAll { $0.done }
        commit()
    }

    func clearAll() {
        items.removeAll()
        center.removeAllDeliveredNotifications()
        commit()
    }

    // Boutons de la notification (Fait, +1 h, Demain).
    func handle(action: String, id: UUID?) {
        guard let id = id, let i = items.firstIndex(where: { $0.id == id }) else { return }
        switch action {
        case "DONE":
            items[i].done = true
        case "PLUS1H":
            items[i].due = Date().addingTimeInterval(3600)
        case "TOMORROW":
            var d = items[i].due
            repeat {
                d = Calendar.current.date(byAdding: .day, value: 1, to: d) ?? d.addingTimeInterval(86400)
            } while d <= Date()
            items[i].due = d
        default:
            return
        }
        clearDelivered(id)
        commit()
    }

    // MARK: Notifications

    private func clearDelivered(_ id: UUID) {
        let target = id.uuidString
        center.getDeliveredNotifications { [center] list in
            let ids = list
                .filter { ($0.request.content.userInfo["rid"] as? String) == target }
                .map { $0.request.identifier }
            center.removeDeliveredNotifications(withIdentifiers: ids)
        }
    }

    // iOS garde au maximum 64 notifications programmées : on en garde 60.
    private func rescheduleAll() {
        center.removeAllPendingNotificationRequests()
        var budget = maxPending
        let every = Double(max(1, settings.everyMinutes)) * 60
        let count = settings.insistant ? repeats : 1
        let upcoming = items.filter { !$0.done }.sorted { $0.due < $1.due }

        for r in upcoming {
            for k in 0..<count {
                if budget <= 0 { return }
                let date = r.due.addingTimeInterval(Double(k) * every)
                if date.timeIntervalSinceNow < 2 { continue }

                let content = UNMutableNotificationContent()
                content.title = r.title
                content.body = k == 0 ? "C’est l’heure." : "Rappel répété. Touche Fait pour arrêter."
                content.sound = settings.sound ? UNNotificationSound.default : nil
                content.categoryIdentifier = "REMINDER"
                content.userInfo = ["rid": r.id.uuidString]

                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                let request = UNNotificationRequest(identifier: "\(r.id.uuidString)-\(k)", content: content, trigger: trigger)
                center.add(request)
                budget -= 1
            }
        }
    }
}
