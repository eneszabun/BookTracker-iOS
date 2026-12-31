import Foundation

/// Okuma günlüğü ve bitiş tarihlerinden türetilen istatistikler
struct ReadingStats {
    struct DayPages: Identifiable, Equatable {
        let date: Date
        let pages: Int
        var id: Date { date }
    }

    struct MonthBooks: Identifiable, Equatable {
        let month: Int
        let count: Int
        var id: Int { month }
    }

    struct Note: Identifiable, Equatable {
        let id: String
        let date: Date
        let text: String
        let book: BookClass
    }

    let year: Int
    /// Bu yıl bitirilenler, bitiş tarihine göre (eskiden yeniye)
    let booksThisYear: [BookClass]
    let totalBooks: Int
    let totalPages: Int
    /// Bugün dahil son 7 gün
    let lastSevenDays: [DayPages]
    let booksByMonth: [MonthBooks]
    /// Bugün ya da dün biten, aralıksız okunan gün sayısı
    let streak: Int
    let recentNotes: [Note]

    var pagesThisWeek: Int { lastSevenDays.reduce(0) { $0 + $1.pages } }

    init(
        read: [BookClass],
        reading: [BookClass],
        now: Date = Date(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) {
        let currentYear = calendar.component(.year, from: now)
        year = currentYear
        totalBooks = read.count

        let finished = read
            .compactMap { book in book.readDate.map { (book: book, date: $0) } }
            .filter { calendar.component(.year, from: $0.date) == currentYear }
            .sorted { $0.date < $1.date }
        booksThisYear = finished.map { $0.book }

        var monthCounts = Array(repeating: 0, count: 12)
        for item in finished { monthCounts[calendar.component(.month, from: item.date) - 1] += 1 }
        booksByMonth = monthCounts.enumerated().map { MonthBooks(month: $0.offset + 1, count: $0.element) }

        // Eski kayıtlarda aynı giriş hem "Okundu" hem "Okunuyor"da bulunabilir
        var seen = Set<String>()
        var entries: [(entry: ReadingEntry, book: BookClass)] = []
        for book in reading + read {
            for entry in book.readingEntries ?? [] where seen.insert(entry.id).inserted {
                entries.append((entry, book))
            }
        }

        totalPages = entries.reduce(0) { $0 + $1.entry.pagesRead }

        var pagesByDay: [Date: Int] = [:]
        for item in entries { pagesByDay[calendar.startOfDay(for: item.entry.date), default: 0] += item.entry.pagesRead }

        let today = calendar.startOfDay(for: now)
        lastSevenDays = (0..<7).reversed().compactMap { offset in
            calendar.date(byAdding: .day, value: -offset, to: today).map {
                DayPages(date: $0, pages: pagesByDay[$0] ?? 0)
            }
        }

        var days = 0
        var cursor = today
        if pagesByDay[cursor] == nil, let yesterday = calendar.date(byAdding: .day, value: -1, to: today) {
            cursor = yesterday
        }
        while pagesByDay[cursor] != nil {
            days += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        streak = days

        recentNotes = entries
            .compactMap { item -> Note? in
                let text = item.entry.note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !text.isEmpty else { return nil }
                return Note(id: item.entry.id, date: item.entry.date, text: text, book: item.book)
            }
            .sorted { $0.date > $1.date }
            .prefix(6)
            .map { $0 }
    }
}
