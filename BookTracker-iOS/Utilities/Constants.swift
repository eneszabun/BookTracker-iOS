import Foundation

struct Constants {
    /// Uygulama yalnızca Türkçe; tarih ve sayılar cihaz dilinden bağımsız biçimlenir
    static let locale = Locale(identifier: "tr_TR")

    struct Preferences {
        static let colorScheme = "appColorScheme"
        static let readingGoal = "readingGoalBookCount"
        static let defaultReadingGoal = 12
    }

    /// Firebase Hosting'deki sayfalar (`hosting/` klasörü)
    struct Web {
        static let host = "booktracker-ios-afc12.web.app"
        static let privacy = URL(string: "https://\(host)/gizlilik")!
        static let support = URL(string: "https://\(host)/destek")!

        static func invite(username: String) -> URL { URL(string: "https://\(host)/u/\(username)")! }
    }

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
        static let reportsCollection = "reports"
        static let buddyReadsCollection = "buddyReads"
        static let abandonedCollection = "abandoned"
        static let profilesCollection = "profiles"
        static let usernamesCollection = "usernames"
        static let friendshipsCollection = "friendships"
        static let sharedLibrariesCollection = "sharedLibraries"
    }
    
    struct UI {
        static let cornerRadius: CGFloat = 20
        static let controlRadius: CGFloat = 14
        static let spacing: CGFloat = 16
        static let coverRatio: CGFloat = 1.5
    }
}
