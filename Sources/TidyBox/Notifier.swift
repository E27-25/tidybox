import Foundation
import TidyCore
import UserNotifications

/// The weekly "time to tidy up" reminder.
@MainActor
final class Notifier {
    static let shared = Notifier()
    private let id = "tidybox.weekly-review"

    /// Notifications need an app bundle; when started with `swift run` there is none, so this does nothing.
    func schedule(settings: TidySettings) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard settings.notifications else { return }
        let id = self.id
        let weekday = settings.reviewWeekday
        let hour = settings.reviewHour
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "Time for your weekly tidy-up"
            content.body = "Ten minutes to clear To Decide and keep your streak going."
            var when = DateComponents()
            when.weekday = weekday
            when.hour = hour
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)
            let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
            UNUserNotificationCenter.current().add(request) { _ in }
        }
    }
}
