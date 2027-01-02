import Foundation

/// Uygulamanın widget'a bıraktığı özet. Widget ağa ve hesaba erişmez, yalnızca bunu okur.
struct WidgetSnapshot: Codable, Equatable {
    static let appGroup = "group.com.eneszabun.booktracker"
    private static let key = "widgetSnapshot"

    /// Okunan kitap yoksa nil
    var bookTitle: String?
    var bookAuthor: String?
    var progress: Double?
    var progressText: String?
    var goalText: String
    var goalProgress: Double
    var streak: Int
    var pagesToday: Int
    var hasReadToday: Bool
    var date: Date

    static func load(from defaults: UserDefaults? = UserDefaults(suiteName: appGroup)) -> WidgetSnapshot? {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(WidgetSnapshot.self, from: $0) }
    }

    static func save(_ snapshot: WidgetSnapshot?, to defaults: UserDefaults? = UserDefaults(suiteName: appGroup)) {
        defaults?.set(snapshot.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
    }

    /// Uygulama açılmadan gün geçtiyse "bugün" sıfırlanır, arada okunmadan geçen gün varsa seri biter
    func asOf(_ now: Date, calendar: Calendar = .current) -> WidgetSnapshot {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        guard days > 0 else { return self }
        var copy = self
        copy.pagesToday = 0
        copy.hasReadToday = false
        if days > 1 || !hasReadToday { copy.streak = 0 }
        return copy
    }
}
