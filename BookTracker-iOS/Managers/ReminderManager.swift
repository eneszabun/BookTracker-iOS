import Foundation
import UserNotifications

/// Kullanıcının seçtiği saatte günlük okuma hatırlatması. Bildirim cihazda kurulur, sunucuya bilgi gitmez.
final class ReminderManager: ObservableObject {
    static let shared = ReminderManager()
    static let identifier = "daily-reading-reminder"

    @Published private(set) var isOn: Bool
    @Published private(set) var isDenied = false
    /// Gece yarısından itibaren dakika
    @Published private(set) var minutes: Int

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isOn = defaults.bool(forKey: "reminderIsOn")
        minutes = defaults.object(forKey: "reminderMinutes") as? Int ?? 21 * 60
    }

    var time: Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
    }

    func setTime(_ date: Date) {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        minutes = (parts.hour ?? 21) * 60 + (parts.minute ?? 0)
        defaults.set(minutes, forKey: "reminderMinutes")
        if isOn { schedule() }
    }

    func setOn(_ value: Bool) {
        isDenied = false
        guard value else {
            save(false)
            return
        }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            DispatchQueue.main.async {
                self?.isDenied = !granted
                self?.save(granted)
            }
        }
    }

    private func save(_ value: Bool) {
        isOn = value
        defaults.set(value, forKey: "reminderIsOn")
        if value {
            schedule()
        } else {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.identifier])
        }
    }

    private func schedule() {
        let content = UNMutableNotificationContent()
        content.title = "Okuma zamanı"
        content.body = "Kaldığın yerden birkaç sayfa okumaya ne dersin?"
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: minutes / 60, minute: minutes % 60), repeats: true)
        // Aynı kimlik önceki hatırlatmanın yerine geçer
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.identifier, content: content, trigger: trigger))
    }
}
