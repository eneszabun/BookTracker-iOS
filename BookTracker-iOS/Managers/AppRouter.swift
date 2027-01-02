import Foundation

/// Davet bağlantısı, widget ve Kestirmeler'in uygulamada açtığı yer
final class AppRouter: ObservableObject {
    enum Destination: Equatable {
        case invite(username: String)
        case addEntry
        case today
    }

    static let shared = AppRouter()

    /// Oturum açılana ve ekran hazır olana dek bekler
    @Published var destination: Destination?

    func open(_ url: URL) {
        destination = Self.destination(for: url) ?? destination
    }

    /// `booktracker://u/ayse`, `booktracker://okuma-ekle` ve davet sayfasının adresi
    static func destination(for url: URL) -> Destination? {
        var parts = url.pathComponents.filter { $0 != "/" }
        switch url.scheme {
        case "booktracker": if let host = url.host() { parts.insert(host, at: 0) }
        case "https": guard url.host() == Constants.Web.host else { return nil }
        default: return nil
        }
        switch parts.first {
        case "u":
            guard parts.count == 2, Username.isValid(Username.normalized(parts[1])) else { return nil }
            return .invite(username: Username.normalized(parts[1]))
        case "okuma-ekle": return .addEntry
        case "bugun": return .today
        default: return nil
        }
    }
}
