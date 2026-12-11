import Foundation
import UserNotifications

/// 타이머 종료 알림과 습관 알림
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()
    private let center = UNUserNotificationCenter.current()

    func setup() {
        center.delegate = self
    }

    func requestAuthorization() {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    private func sound(_ soundID: String) -> UNNotificationSound? {
        if soundID == "none" { return nil }
        return UNNotificationSound(named: UNNotificationSoundName(rawValue: "\(soundID).wav"))
    }

    // MARK: 타이머

    struct TimerAlert {
        var date: Date
        var title: String
        var body: String
    }

    func scheduleTimer(_ alerts: [TimerAlert], soundID: String) {
        cancelTimer()
        for (i, a) in alerts.enumerated() where a.date > Date() {
            let content = UNMutableNotificationContent()
            content.title = a.title
            content.body = a.body
            content.sound = sound(soundID)
            content.interruptionLevel = .timeSensitive
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, a.date.timeIntervalSinceNow), repeats: false)
            center.add(UNNotificationRequest(identifier: "timer-\(i)", content: content, trigger: trigger))
        }
    }

    func cancelTimer() {
        let ids = (0..<6).map { "timer-\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    // MARK: 습관

    func rescheduleHabits(_ habits: [Habit], categories: [FocusCategory], enabled: Bool, soundID: String) {
        center.getPendingNotificationRequests { [center] requests in
            let old = requests.map(\.identifier).filter { $0.hasPrefix("habit-") }
            center.removePendingNotificationRequests(withIdentifiers: old)
            guard enabled else { return }
            for h in habits where h.enabled {
                let catName = categories.first { $0.id == h.categoryID }?.name
                for wd in h.weekdays {
                    let content = UNMutableNotificationContent()
                    content.title = h.title.isEmpty ? "집중할 시간이에요" : h.title
                    content.body = catName.map { "\($0) 세션을 시작해 볼까요?" } ?? "얼티밋 포커스를 열어 집중을 시작하세요."
                    content.sound = soundID == "none" ? .default : UNNotificationSound(named: UNNotificationSoundName(rawValue: "\(soundID).wav"))
                    var dc = DateComponents()
                    dc.hour = h.hour
                    dc.minute = h.minute
                    dc.weekday = wd
                    let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
                    center.add(UNNotificationRequest(identifier: "habit-\(h.id.uuidString)-\(wd)", content: content, trigger: trigger))
                }
            }
        }
    }

    // MARK: Delegate

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // 앱을 보고 있을 때 타이머 종료는 앱이 직접 소리를 냅니다.
        if notification.request.identifier.hasPrefix("timer-") {
            completionHandler([])
        } else {
            completionHandler([.banner, .sound, .list])
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        completionHandler()
    }
}
