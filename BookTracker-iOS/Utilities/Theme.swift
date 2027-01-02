import SwiftUI

extension ReadingStatus {
    var title: String {
        switch self {
        case .reading: return "Okunuyor"
        case .read: return "Okundu"
        case .abandoned: return "Yarım"
        default: return "Okunacak"
        }
    }

    var systemImage: String {
        switch self {
        case .reading: return "book.fill"
        case .read: return "checkmark.circle.fill"
        case .abandoned: return "pause.circle.fill"
        default: return "bookmark.fill"
        }
    }

    var color: Color {
        switch self {
        case .reading: return Theme.reading
        case .read: return Theme.read
        case .abandoned: return Theme.textSecondary
        default: return Theme.wantToRead
        }
    }
}
