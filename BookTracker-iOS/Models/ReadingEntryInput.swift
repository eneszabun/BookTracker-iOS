import Foundation

/// Okuma girişi formundaki değerin okunan sayfa sayısına çevrilmesi
struct ReadingEntryInput: Equatable {
    enum Mode: String, CaseIterable, Identifiable {
        case currentPage = "Kaldığım sayfa"
        case pagesRead = "Okuduğum sayfa"

        var id: String { rawValue }
    }

    enum Validation: Equatable {
        case empty
        case invalid(String)
        case valid(pagesRead: Int, finishesBook: Bool)
    }

    var mode: Mode = .currentPage
    var text = ""

    func validate(currentPage: Int, pageCount: Int?) -> Validation {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return .empty }
        guard let value = Int(trimmed), value > 0, value < 100_000 else {
            return .invalid("Geçerli bir sayfa sayısı gir.")
        }

        let target = mode == .currentPage ? value : currentPage + value
        guard target > currentPage else {
            return .invalid("Zaten \(currentPage). sayfadasın; daha ileri bir sayfa gir.")
        }
        guard let pageCount, pageCount > 0 else {
            return .valid(pagesRead: target - currentPage, finishesBook: false)
        }
        guard target <= pageCount else {
            return .invalid("Bu kitap \(pageCount) sayfa. En fazla \(max(pageCount - currentPage, 0)) sayfa kaldı.")
        }
        return .valid(pagesRead: target - currentPage, finishesBook: target == pageCount)
    }
}
