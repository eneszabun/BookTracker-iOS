import Foundation

/// Bir yılın okuma hedefi
struct ReadingGoal: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case books
        case pages
        case days

        var id: String { rawValue }

        var title: String {
            switch self {
            case .books: return "Kitap sayısı"
            case .pages: return "Sayfa sayısı"
            case .days: return "Okunan gün"
            }
        }

        var unit: String {
            switch self {
            case .books: return "kitap"
            case .pages: return "sayfa"
            case .days: return "gün"
            }
        }

        var range: ClosedRange<Int> {
            switch self {
            case .books: return 1...365
            case .pages: return 500...100_000
            case .days: return 5...366
            }
        }

        var step: Int {
            switch self {
            case .books: return 1
            case .pages: return 500
            case .days: return 5
            }
        }

        var defaultTarget: Int {
            switch self {
            case .books: return Constants.Preferences.defaultReadingGoal
            case .pages: return 4_000
            case .days: return 200
            }
        }
    }

    var kind: Kind = .books
    var target: Int = Constants.Preferences.defaultReadingGoal

    func done(in stats: ReadingStats) -> Int {
        switch kind {
        case .books: return stats.booksThisYear.count
        case .pages: return stats.pagesThisYear
        case .days: return stats.daysReadThisYear
        }
    }

    /// "12 kitap", "4.000 sayfa"
    func text(for amount: Int) -> String {
        "\(amount.formatted(.number.locale(Constants.locale))) \(kind.unit)"
    }
}
