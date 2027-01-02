import WidgetKit

enum WidgetUpdater {
    static func update(reading: BookClass?, stats: ReadingStats, goal: ReadingGoal) {
        let done = goal.done(in: stats)
        save(WidgetSnapshot(
            bookTitle: reading?.mainTitle,
            bookAuthor: reading?.authorText,
            progress: reading.flatMap { ($0.totalAmount ?? 0) > 0 ? $0.readingProgressPercentage / 100 : nil },
            progressText: reading.map { book in
                let unit = book.readingUnit == .minutes ? "dk" : "sayfa"
                let current = book.currentPage ?? 0
                return book.totalAmount.map { "\(current) / \($0) \(unit)" } ?? "\(current) \(unit)"
            },
            goalText: "\(done.formatted(.number.locale(Constants.locale))) / \(goal.text(for: goal.target))",
            goalProgress: min(Double(done) / Double(max(goal.target, 1)), 1),
            streak: stats.streak,
            pagesToday: stats.pagesToday,
            hasReadToday: stats.hasReadToday,
            date: Date()
        ))
    }

    /// Oturum kapanınca ana ekranda önceki hesabın kitabı kalmaz
    static func clear() { save(nil) }

    private static func save(_ snapshot: WidgetSnapshot?) {
        var old = WidgetSnapshot.load()
        // Yalnızca tarih değiştiyse widget yenileme hakkı harcanmaz
        if let snapshot, let previous = old, Calendar.current.isDate(previous.date, inSameDayAs: snapshot.date) { old?.date = snapshot.date }
        guard old != snapshot else { return }
        WidgetSnapshot.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
