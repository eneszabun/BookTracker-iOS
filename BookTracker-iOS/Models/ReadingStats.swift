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
        let isQuote: Bool
        let book: BookClass
    }

    /// Yıla bağlı değerlerin ait olduğu yıl
    let year: Int
    /// Kaydı bulunan yıllar, yeniden eskiye; içinde bulunulan yıl her zaman vardır
    let availableYears: [Int]
    /// Seçilen yılda bitirilenler, bitiş tarihine göre (eskiden yeniye). Tekrar okunan kitap her bitişinde yer alır.
    let booksThisYear: [BookClass]
    let pagesThisYear: Int
    let minutesThisYear: Int
    let daysReadThisYear: Int
    let totalBooks: Int
    /// İlk okumalar dışındaki bitirmeler
    let rereadCount: Int
    let totalPages: Int
    let totalMinutes: Int
    /// Bugün dahil son 7 gün
    let lastSevenDays: [DayPages]
    let minutesThisWeek: Int
    let booksByMonth: [MonthBooks]
    /// Bugün ya da dün biten, aralıksız okunan gün sayısı
    let streak: Int
    let pagesToday: Int
    let hasReadToday: Bool
    /// Bütün not ve alıntılar, yeniden eskiye
    let notes: [Note]

    var pagesThisWeek: Int { lastSevenDays.reduce(0) { $0 + $1.pages } }
    var recentNotes: [Note] { Array(notes.prefix(6)) }

    init(
        read: [BookClass],
        reading: [BookClass],
        abandoned: [BookClass] = [],
        year selectedYear: Int? = nil,
        now: Date = Date(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) {
        let currentYear = calendar.component(.year, from: now)
        let year = selectedYear ?? currentYear
        func isInYear(_ date: Date) -> Bool { calendar.component(.year, from: date) == year }
        self.year = year
        totalBooks = read.count
        rereadCount = read.reduce(0) { $0 + ($1.pastReadings?.count ?? 0) }

        let completions = read.flatMap { book in book.completedReadings.map { (book: book, reading: $0) } }
        let finished = completions
            .compactMap { item in item.reading.finishedDate.map { (book: item.book, date: $0) } }
            .filter { isInYear($0.date) }
            .sorted { $0.date < $1.date }
        booksThisYear = finished.map(\.book)

        var monthCounts = Array(repeating: 0, count: 12)
        for item in finished { monthCounts[calendar.component(.month, from: item.date) - 1] += 1 }
        booksByMonth = monthCounts.enumerated().map { MonthBooks(month: $0.offset + 1, count: $0.element) }

        // Eski kayıtlarda aynı giriş hem "Okundu" hem "Okunuyor"da bulunabilir
        var seen = Set<String>()
        var entries: [(entry: ReadingEntry, book: BookClass)] = []
        var totals: [ReadingUnit: Int] = [:]
        for book in reading + abandoned + read {
            var logged = 0, repeated = 0
            for entry in book.readingEntries ?? [] {
                if seen.insert(entry.id).inserted {
                    entries.append((entry, book))
                    logged += entry.pagesRead
                } else {
                    repeated += entry.pagesRead
                }
            }
            let past = (book.pastReadings ?? []).reduce(0) { $0 + ($1.amount ?? 0) }
            // Günlüğe girilmeden okunan sayfalar yalnızca toplamda yer alır; hangi gün okunduğu bilinmez
            totals[book.readingUnit, default: 0] += max((book.currentPage ?? 0) - repeated + past, logged)
        }
        totalPages = totals[.pages] ?? 0
        totalMinutes = totals[.minutes] ?? 0

        var yearTotals: [ReadingUnit: Int] = [:]
        for item in entries where isInYear(item.entry.date) {
            yearTotals[item.entry.unit ?? .pages, default: 0] += item.entry.pagesRead
        }
        for item in completions {
            guard let date = item.reading.finishedDate, isInYear(date) else { continue }
            yearTotals[item.reading.unit ?? .pages, default: 0] += item.book.unloggedAmount(of: item.reading)
        }
        pagesThisYear = yearTotals[.pages] ?? 0
        minutesThisYear = yearTotals[.minutes] ?? 0

        var pagesByDay: [Date: Int] = [:]
        var minutesByDay: [Date: Int] = [:]
        for item in entries where item.entry.pagesRead > 0 {
            let day = calendar.startOfDay(for: item.entry.date)
            if item.entry.unit == .minutes {
                minutesByDay[day, default: 0] += item.entry.pagesRead
            } else {
                pagesByDay[day, default: 0] += item.entry.pagesRead
            }
        }
        let readingDays = Set(pagesByDay.keys).union(minutesByDay.keys)
        daysReadThisYear = readingDays.filter(isInYear).count

        let today = calendar.startOfDay(for: now)
        pagesToday = pagesByDay[today] ?? 0
        hasReadToday = readingDays.contains(today)
        let week = (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        lastSevenDays = week.map { DayPages(date: $0, pages: pagesByDay[$0] ?? 0) }
        minutesThisWeek = week.reduce(0) { $0 + (minutesByDay[$1] ?? 0) }

        var days = 0
        var cursor = today
        if !readingDays.contains(cursor), let yesterday = calendar.date(byAdding: .day, value: -1, to: today) {
            cursor = yesterday
        }
        while readingDays.contains(cursor) {
            days += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        streak = days

        notes = entries
            .compactMap { item -> Note? in
                let text = item.entry.note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !text.isEmpty else { return nil }
                return Note(id: item.entry.id, date: item.entry.date, text: text, isQuote: item.entry.isQuote == true, book: item.book)
            }
            .sorted { $0.date > $1.date }

        let years = completions.compactMap(\.reading.finishedDate) + entries.map(\.entry.date)
        availableYears = Set(years.map { calendar.component(.year, from: $0) } + [currentYear]).sorted(by: >)
    }
}
