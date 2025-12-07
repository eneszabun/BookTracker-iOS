import Foundation

struct Constants {
    struct API {
        static let googleBooksBaseURL = "https://www.googleapis.com/books/v1"
        static let googleBooksAPIKey = "AIzaSyCimrjgWsbKwlTsfaoQR3xOGEv9meiyPx0"
    }
    
    struct Firestore {
        static let usersCollection = "users"
        static let booksCollection = "books"
        static let wantToReadCollection = "wantToRead"
        static let bookshelvesCollection = "bookshelves"
    }
    
    struct UI {
        static let cornerRadius: CGFloat = 8
        static let shadowRadius: CGFloat = 2
    }
}
