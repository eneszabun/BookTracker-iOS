import Foundation

/// Okuma girişi formundaki değerin okunan miktara çevrilmesi
struct ReadingEntryInput: Equatable {
    enum Mode: CaseIterable, Identifiable {
        case currentPage
        case pagesRead
        case percent

        var id: Self { self }

        func title(for unit: ReadingUnit) -> String {
            switch self {
            case .currentPage: return unit == .pages ? "Kaldığım sayfa" : "Kaldığım dakika"
            case .pagesRead: return unit == .pages ? "Okuduğum" : "Dinlediğim"
            case .percent: return "Yüzde"
            }
        }
    }

    enum Validation: Equatable {
        case empty
        case invalid(String)
        case valid(pagesRead: Int, finishesBook: Bool)
    }

    var mode: Mode = .currentPage
    var text = ""

    /// Girilen değerin kitapta denk geldiği yer; değer okunamıyorsa nil
    private func target(currentPage: Int, total: Int?) -> Int? {
        guard let value = Int(text.trimmingCharacters(in: .whitespaces)), value > 0, value < 100_000 else { return nil }
        switch mode {
        case .currentPage: return value
        case .pagesRead: return currentPage + value
        case .percent:
            guard value <= 100, let total, total > 0 else { return nil }
            return Int((Double(total * value) / 100).rounded(.up))
        }
    }

    /// Kayıtlı uzunluk elindeki baskıdan kısa olabilir; ekran düzeltmeyi önerir
    func exceedsTotal(currentPage: Int, total: Int?) -> Bool {
        guard let total, total > 0, let target = target(currentPage: currentPage, total: total) else { return false }
        return target > total
    }

    func validate(currentPage: Int, pageCount: Int?, unit: ReadingUnit = .pages) -> Validation {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return .empty }
        if mode == .percent, pageCount ?? 0 <= 0 {
            return .invalid("Yüzde için önce kitabın toplam \(unit.name) sayısını gir.")
        }
        guard let target = target(currentPage: currentPage, total: pageCount) else {
            return .invalid(mode == .percent ? "1 ile 100 arasında bir yüzde gir." : "Geçerli bir \(unit.name) sayısı gir.")
        }
        guard target > currentPage else {
            return .invalid("Zaten \(currentPage). \(unit.name)dasın; daha ileri bir yer gir.")
        }
        guard let pageCount, pageCount > 0 else {
            return .valid(pagesRead: target - currentPage, finishesBook: false)
        }
        guard target <= pageCount else {
            return .invalid("Bu kitap \(pageCount) \(unit.name). En fazla \(max(pageCount - currentPage, 0)) \(unit.name) kaldı.")
        }
        return .valid(pagesRead: target - currentPage, finishesBook: target == pageCount)
    }
}
