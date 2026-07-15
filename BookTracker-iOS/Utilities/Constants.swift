import Foundation

struct Constants {
    struct API {
        static let googleBooksBaseURL = "https://www.googleapis.com/books/v1"

        /// Google Books API anahtarı. Kaynak koda gömülmez; Info.plist içindeki
        /// `GoogleBooksAPIKey` alanından (build ayarı `$(GOOGLE_BOOKS_API_KEY)` üzerinden
        /// Secrets.xcconfig'ten) okunur. Tanımlı değilse boş döner ve anahtarsız
        /// (rate-limit'li) isteğe düşülür.
        static var googleBooksAPIKey: String {
            let value = Bundle.main.object(forInfoDictionaryKey: "GoogleBooksAPIKey") as? String ?? ""
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            // Info.plist değişkeni çözülmediyse ham "$(...)" kalabilir; bunu boş say
            if trimmed.isEmpty || trimmed.hasPrefix("$(") {
                return ""
            }
            return trimmed
        }
    }
    
    struct Firestore {
        static let usersCollection = "users"
        static let booksCollection = "books"
        static let wantToReadCollection = "wantToRead"
        static let currentlyReadingCollection = "currentlyReading"
        static let bookshelvesCollection = "bookshelves"
    }
    
    struct UI {
        static let cornerRadius: CGFloat = 8
        static let shadowRadius: CGFloat = 2
    }
}
