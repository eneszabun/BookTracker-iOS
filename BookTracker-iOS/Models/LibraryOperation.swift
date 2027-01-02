import Foundation

enum LibraryError: LocalizedError, Equatable {
    case invalidBook
    case notReading
    case invalidInput(String)

    var errorDescription: String? {
        switch self {
        case .invalidBook: return "Geçersiz kitap bilgisi."
        case .notReading: return "Bu kitap artık okunuyor listesinde değil."
        case .invalidInput(let message): return message
        }
    }
}

/// Bir işlemin sonucu: kitabın son hâli, bulunacağı liste ve çıkacağı listeler
struct BookPlacement {
    let book: BookClass
    let list: BookList
    var removedFrom: Set<BookList> = []
}

/// Kitabın listeler arasındaki hareketlerinin kuralları. Sunucu, misafir ve test katmanları
/// aynı kuralları kullansın diye saklama biçiminden bağımsızdır.
/// Girdi her zaman kayıtlı hâldir: ekrandaki kopya eskiyse başka cihazdaki girişler kaybolmaz.
struct LibraryOperation {
    typealias Stored = [BookList: BookClass]

    let run: (Stored) throws -> BookPlacement

    /// Okumaya başlar. Zaten okunuyorsa ilerleme korunur, yarım bırakılan kitap kaldığı yerden sürer.
    static func start(_ book: BookClass, now: Date = Date()) -> LibraryOperation {
        LibraryOperation { stored in
            let started: BookClass
            if let reading = stored[.currentlyReading] {
                started = reading
            } else if let abandoned = stored[.abandoned] {
                started = abandoned.updatingReadingProgress(status: .reading)
            } else {
                var fresh = (stored[.wantToRead] ?? stored[.read] ?? book).startingReading(at: now)
                fresh.addedDate = fresh.addedDate ?? now
                started = fresh
            }
            return BookPlacement(book: started, list: .currentlyReading, removedFrom: [.wantToRead, .abandoned])
        }
    }

    /// Günlüğe giriş ekler; kitabın sonuna gelindiyse aynı işlemde "Okundu"ya taşır
    static func add(_ entry: ReadingEntry, to book: BookClass) -> LibraryOperation {
        LibraryOperation { stored in
            guard entry.pagesRead > 0 else { throw LibraryError.invalidInput("Okunan miktar 0'dan büyük olmalı.") }
            let base = stored[.currentlyReading] ?? book
            let updated = base
                .updatingReadingProgress(status: .reading, startedReadingDate: base.startedReadingDate ?? entry.date)
                .addingReadingEntry(entry)
            if let total = updated.totalAmount, total > 0, (updated.currentPage ?? 0) >= total {
                return finished(updated, started: nil, finished: entry.date, stored: stored)
            }
            return BookPlacement(book: updated, list: .currentlyReading)
        }
    }

    /// `date` nil ise kitap ne zaman bittiği bilinmeden okundu sayılır
    static func finish(_ book: BookClass, started: Date? = nil, at date: Date?) -> LibraryOperation {
        LibraryOperation { stored in
            finished(stored[.currentlyReading] ?? stored[.abandoned] ?? stored[.wantToRead] ?? book, started: started, finished: date, stored: stored)
        }
    }

    /// Okumayı bırakır; ilerleme, günlük ve notlar durur
    static func abandon(_ book: BookClass) -> LibraryOperation {
        LibraryOperation { stored in
            guard let reading = stored[.currentlyReading] else { throw LibraryError.notReading }
            return BookPlacement(
                book: reading.updatingReadingProgress(status: .abandoned),
                list: .abandoned,
                removedFrom: [.currentlyReading]
            )
        }
    }

    /// Kitabı bulunduğu listede değiştirir
    static func edit(in list: BookList, _ change: @escaping (BookClass) throws -> BookClass) -> LibraryOperation {
        LibraryOperation { stored in
            guard let book = stored[list] else {
                throw list == .currentlyReading ? LibraryError.notReading : LibraryError.invalidBook
            }
            return BookPlacement(book: try change(book), list: list)
        }
    }

    private static func finished(_ book: BookClass, started: Date?, finished: Date?, stored: Stored) -> BookPlacement {
        var result = book.finishingReading(at: finished, previousRead: stored[.read])
        if let started { result.startedReadingDate = started }
        result.addedDate = result.addedDate ?? Date()
        return BookPlacement(book: result, list: .read, removedFrom: [.currentlyReading, .wantToRead, .abandoned])
    }
}

/// Kaydın tek bir bilgisini değiştirir; okuma ilerlemesine dokunmadığı için çevrimdışıyken de yazılabilir
enum BookChange {
    case pageCount(Int)
    case duration(Int)
    case unit(ReadingUnit)
    case cover(ImageLinks)
    case tags([String])
    case hidden(Bool)
    case queueOrder(Double)
    case dates(started: Date?, finished: Date?)
    case details(title: String, authors: [String], publisher: String?, isbn: String?, pageCount: Int?)

    func applied(to book: BookClass) -> BookClass {
        var copy = book
        switch self {
        case .pageCount(let count):
            copy.pageCount = count
            if copy.readingStatus == .read, copy.readingUnit == .pages { copy.currentPage = count }
        case .duration(let minutes): copy.durationMinutes = minutes
        case .unit(let unit): copy.unit = unit
        case .cover(let links): copy.imageLinks = links
        case .tags(let tags): copy.tags = tags
        case .hidden(let isHidden): copy.isHidden = isHidden
        case .queueOrder(let order): copy.queueOrder = order
        case .dates(let started, let finished):
            copy.startedReadingDate = started
            copy.readDate = finished
        case .details(let title, let authors, let publisher, let isbn, let pageCount):
            copy.title = title
            copy.authors = authors
            copy.publisher = publisher
            copy.isbn = isbn
            if let pageCount { copy = BookChange.pageCount(pageCount).applied(to: copy) }
        }
        return copy
    }
}
