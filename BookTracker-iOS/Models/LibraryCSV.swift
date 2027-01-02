import Foundation

/// Goodreads biçiminde içe ve dışa aktarma; dışa aktarılan dosya başka uygulamalara ve buraya geri alınabilir
enum LibraryCSV {
    private static let header = [
        "Book Id", "Title", "Author", "Additional Authors", "ISBN", "ISBN13", "My Rating", "Publisher", "Number of Pages",
        "Year Published", "Date Read", "Date Added", "Bookshelves", "Exclusive Shelf", "My Review", "Private Notes", "Read Count"
    ]

    enum ImportError: LocalizedError {
        case unreadable
        case missingColumns

        var errorDescription: String? {
            switch self {
            case .unreadable: return "Dosya okunamadı. CSV dosyası seçtiğinden emin ol."
            case .missingColumns: return "Dosyada “Title” sütunu yok. Goodreads'ten indirdiğin CSV dosyasını seç."
            }
        }
    }

    // MARK: - Dışa aktarma

    static func export(_ books: [ListedBook]) -> String {
        let rows = books.map { item -> [String] in
            let book = item.book
            let notes = (book.readingEntries ?? []).compactMap { entry -> String? in
                guard let note = entry.note, !note.isEmpty else { return nil }
                return "\(dayText(entry.date)): \(note)"
            }
            return [
                book.firestoreId, book.title, book.authors.first ?? "", book.authors.dropFirst().joined(separator: ", "),
                "", book.isbn ?? "", String(book.userRating ?? 0), book.publisher ?? "", book.pageCount.map(String.init) ?? "",
                book.publishedYear.map(String.init) ?? "", book.readDate.map(dayText) ?? "", book.addedDate.map(dayText) ?? "",
                (book.tags ?? []).joined(separator: ", "), shelf(for: item.list), book.userReview ?? "",
                notes.joined(separator: "\n"), String(book.completedReadings.count)
            ]
        }
        // Excel'in Türkçe harfleri tanıması için BOM gerekir
        return "\u{FEFF}" + ([header] + rows).map { $0.map(escaped).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }

    /// Formül gibi başlayan metin tablo uygulamasında çalıştırılmasın diye kesme işaretiyle korunur
    private static func escaped(_ field: String) -> String {
        let isFormula = field.first.map { "=+-@\t".contains($0) } ?? false
        let safe = isFormula ? "'" + field : field
        return safe.contains(where: { ",\"\r\n".contains($0) || $0.isNewline }) ? "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : safe
    }

    private static func shelf(for list: BookList) -> String {
        switch list {
        case .read: return "read"
        case .currentlyReading: return "currently-reading"
        case .wantToRead: return "to-read"
        case .abandoned: return "abandoned"
        }
    }

    // MARK: - İçe aktarma

    static func books(from data: Data, now: Date = Date()) throws -> [ListedBook] {
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1254) else {
            throw ImportError.unreadable
        }
        var rows = rows(in: text)
        guard !rows.isEmpty else { throw ImportError.unreadable }
        let columns = Dictionary(
            rows.removeFirst().enumerated().map { (clean($0.element).lowercased(), $0.offset) },
            uniquingKeysWith: { first, _ in first }
        )
        guard columns["title"] != nil else { throw ImportError.missingColumns }

        return rows.enumerated().compactMap { index, row in
            func value(_ column: String) -> String {
                guard let position = columns[column.lowercased()], position < row.count else { return "" }
                return clean(row[position])
            }
            return book(value, fallbackId: "\(index)", now: now)
        }
    }

    private static func book(_ value: (String) -> String, fallbackId: String, now: Date) -> ListedBook? {
        let title = value("Title")
        guard !title.isEmpty else { return nil }
        let shelf = value("Exclusive Shelf").lowercased()
        let list: BookList
        switch shelf {
        case "read": list = .read
        case "currently-reading": list = .currentlyReading
        case "abandoned", "dnf", "did-not-finish": list = .abandoned
        default: list = .wantToRead
        }

        let isbn = [value("ISBN13"), value("ISBN")].map { $0.filter { $0.isNumber || $0 == "X" } }.first { $0.count >= 10 }
        let id = value("Book Id")
        let others = value("Additional Authors").components(separatedBy: ",").map(clean)
        let pages = Int(value("Number of Pages"))
        var book = BookClass(
            id: BookClass.localIdPrefix + (isbn ?? (id.isEmpty ? "\(fallbackId)-\(title.prefix(40))" : id)),
            title: String(title.prefix(300)),
            authors: ([value("Author")] + others).filter { !$0.isEmpty },
            description: "", imageLinks: nil, averageRating: nil, language: "",
            publishedDate: [value("Original Publication Year"), value("Year Published")].first { !$0.isEmpty } ?? "",
            publisher: value("Publisher").isEmpty ? nil : value("Publisher"),
            categories: nil, pageCount: pages.flatMap { $0 > 0 ? $0 : nil }, isbn: isbn, industryIdentifiers: nil,
            userRating: Int(value("My Rating")).flatMap { (1...5).contains($0) ? $0 : nil },
            userReview: value("My Review").isEmpty ? nil : String(value("My Review").prefix(10_000)),
            ratingsAverage: nil, firstPublishYear: nil, editionCount: nil, authorKey: nil
        )
        book.addedDate = date(value("Date Added")) ?? now
        let shelves = Set(["read", "currently-reading", "to-read", "abandoned"])
        let tags = value("Bookshelves").components(separatedBy: ",").map(clean).filter { !$0.isEmpty && !shelves.contains($0.lowercased()) }
        book.tags = tags.isEmpty ? nil : Array(tags.prefix(20))

        switch list {
        case .read:
            book = book.finishingReading(at: date(value("Date Read")), previousRead: nil)
        case .currentlyReading:
            let added = book.addedDate ?? now
            book = book.startingReading(at: added)
        case .abandoned: book.readingStatus = .abandoned
        case .wantToRead: book.readingStatus = .wantToRead
        }
        return ListedBook(list: list, book: book)
    }

    /// Goodreads ISBN'leri `="978…"` biçiminde yazar
    private static func clean(_ text: String) -> String {
        var result = text.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}")))
        if result.hasPrefix("=\""), result.hasSuffix("\"") { result = String(result.dropFirst(2).dropLast()) }
        if result.hasPrefix("'"), let next = result.dropFirst().first, "=+-@".contains(next) { result.removeFirst() }
        return result
    }

    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        return formatter
    }

    private static let formatters = ["yyyy/MM/dd", "yyyy-MM-dd", "dd.MM.yyyy", "MM/dd/yyyy"].map(formatter)

    private static func dayText(_ date: Date) -> String { formatters[0].string(from: date) }

    private static func date(_ text: String) -> Date? {
        guard !text.isEmpty else { return nil }
        // Gün ortası; saat dilimi değişince tarih kaymasın
        return formatters.lazy.compactMap { $0.date(from: text) }.first?.addingTimeInterval(12 * 3600)
    }

    /// Tırnak içindeki virgül, tırnak ve satır sonlarını koruyan ayrıştırma
    static func rows(in text: String) -> [[String]] {
        var rows: [[String]] = [], row: [String] = [], field = "", isQuoted = false
        var iterator = text.makeIterator()
        var pending: Character?
        while let character = pending ?? iterator.next() {
            pending = nil
            if isQuoted {
                guard character == "\"" else { field.append(character); continue }
                let next = iterator.next()
                if next == "\"" { field.append("\"") } else { isQuoted = false; pending = next }
            } else if character == "\"" && (field.isEmpty || field == "=") {
                // ="978…" biçiminde eşittir işareti tırnaktan önce gelir
                field = ""
                isQuoted = true
            } else if character == "," {
                row.append(field)
                field = ""
            } else if character.isNewline {
                row.append(field)
                if row != [""] { rows.append(row) }
                row = []
                field = ""
            } else {
                field.append(character)
            }
        }
        row.append(field)
        if row != [""] { rows.append(row) }
        return rows
    }
}

extension ListedBook {
    /// Kütüphanede zaten bulunan eserleri ve aynı listede yinelenenleri ayıklar. Yeniden okunan kitap
    /// hem "Okundu" hem "Okunuyor"da bulunabildiği için farklı listelerdeki kayıtlar korunur.
    static func new(in books: [ListedBook], comparedTo existing: [BookClass]) -> [ListedBook] {
        let known = Dictionary(grouping: existing, by: \.titleKey)
        var added: [BookList: [String: [BookClass]]] = [:]
        return books.filter { item in
            let key = item.book.titleKey
            let candidates = (known[key] ?? []) + (added[item.list]?[key] ?? [])
            guard !candidates.contains(where: { $0.isSameWork(as: item.book) }) else { return false }
            added[item.list, default: [:]][key, default: []].append(item.book)
            return true
        }
    }
}
