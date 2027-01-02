import FirebaseAnalytics
import FirebaseCore
import FirebaseCrashlytics
import Foundation

/// Çökme raporu (kapatılabilir) ve izinle açılan kullanım sayıları. Kitap adı, not, e-posta ya da hesap kimliği gönderilmez.
enum Telemetry {
    enum Event: String {
        case bookAdded = "book_added"
        case entryAdded = "entry_added"
        case bookFinished = "book_finished"
        case libraryImported = "library_imported"
        case friendRequestSent = "friend_request_sent"
        case guestStarted = "guest_started"
    }

    static let crashKey = "sharesCrashReports"
    static let usageKey = "sharesUsageStatistics"

    private static var sharesCrashes: Bool { UserDefaults.standard.object(forKey: crashKey) as? Bool ?? true }
    private static var sharesUsage: Bool { UserDefaults.standard.bool(forKey: usageKey) }

    /// Firebase kurulmadıysa (arayüz testleri) hiçbir şey yapmaz
    static func applyPreferences() {
        guard FirebaseApp.app() != nil else { return }
        #if DEBUG
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(false)
        Analytics.setAnalyticsCollectionEnabled(false)
        #else
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(sharesCrashes)
        Analytics.setAnalyticsCollectionEnabled(sharesUsage)
        #endif
    }

    static func log(_ event: Event) {
        guard sharesUsage, FirebaseApp.app() != nil else { return }
        Analytics.logEvent(event.rawValue, parameters: nil)
    }

    /// Kullanıcının gördüğü beklenmeyen hatayı çökme raporlarıyla birlikte toplar
    static func record(_ error: Error) {
        guard sharesCrashes, FirebaseApp.app() != nil else { return }
        let nsError = error as NSError
        // Hata metni kitap adı ya da adres içerebilir; yalnızca türü ve kodu gönderilir
        Crashlytics.crashlytics().record(error: NSError(domain: nsError.domain, code: nsError.code))
    }
}
