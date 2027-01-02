import Foundation

/// İki arkadaşın aynı eseri birlikte okuması. Baskıların sayfaları farklı olabildiği için
/// ilerleme ve notların yeri yüzdeyle tutulur.
struct BuddyRead: Identifiable, Equatable {
    enum Status: String {
        case pending
        case active
    }

    struct Note: Identifiable, Equatable {
        let id: String
        let author: String
        let text: String
        let percent: Int
        let date: Date
    }

    let id: String
    let members: [String]
    let createdBy: String
    var status: Status
    let book: SharedBook
    var progress: [String: Int]

    func friend(of uid: String) -> String? { members.first { $0 != uid } }

    /// Kendi notları ve okuduğu yere kadar olan notlar; kalanların yalnızca yeri söylenir
    static func visibleNotes(_ notes: [Note], for uid: String, percent: Int) -> (shown: [Note], hidden: [Note]) {
        let shown = notes.filter { $0.author == uid || $0.percent <= percent }
        return (shown.sorted { ($0.percent, $0.date) < ($1.percent, $1.date) }, notes.filter { $0.author != uid && $0.percent > percent })
    }
}

extension BookClass {
    /// Birlikte okumada paylaşılan yer; toplam bilinmiyorsa nil
    var buddyPercent: Int? {
        if readingStatus == .read { return 100 }
        guard let total = totalAmount, total > 0 else { return nil }
        return Int(readingProgressPercentage)
    }
}
