import AuthenticationServices
import Foundation
import GoogleSignIn

extension Error {
    /// Kullanıcının giriş penceresini kendisinin kapatması hata olarak gösterilmez
    var isUserCancellation: Bool {
        let nsError = self as NSError
        return (nsError.domain == kGIDSignInErrorDomain && nsError.code == GIDSignInError.canceled.rawValue)
            || (nsError.domain == ASAuthorizationError.errorDomain && nsError.code == ASAuthorizationError.canceled.rawValue)
    }

    /// Firestore güvenlik kuralları isteği reddetti
    var isPermissionDenied: Bool {
        let nsError = self as NSError
        return nsError.domain == "FIRFirestoreErrorDomain" && nsError.code == 7
    }

    var userFacingMessage: String {
        if let urlError = self as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
                return "İnternet bağlantısı yok. Bağlantını kontrol edip tekrar dene."
            case .timedOut:
                return "Bağlantı zaman aşımına uğradı. Tekrar dene."
            case .cannotFindHost, .cannotConnectToHost:
                return "Sunucuya bağlanılamadı. Daha sonra tekrar dene."
            default:
                break
            }
        }
        
        let nsError = self as NSError
        if nsError.domain == "Auth" {
            if let message = nsError.userInfo[NSLocalizedDescriptionKey] as? String, !message.isEmpty {
                return message
            }
            return "Oturum hatası oluştu."
        }
        
        if let socialError = self as? SocialServiceError, let message = socialError.errorDescription {
            return message
        }

        if nsError.domain == ASAuthorizationError.errorDomain {
            return "Apple ile giriş başlatılamadı. Ayarlar'da Apple hesabına giriş yaptığından emin ol. (Kod: A\(nsError.code))"
        }

        if let serviceError = self as? FirestoreServiceError, let message = serviceError.errorDescription {
            return message
        }

        if nsError.domain == "FIRFirestoreErrorDomain" {
            switch nsError.code {
            case 4, 14: // deadlineExceeded, unavailable: transaction'lar çevrimdışıyken çalışmaz
                return "Bu işlem için internet bağlantısı gerekiyor. Bağlantını kontrol edip tekrar dene."
            case 7, 16: // permissionDenied, unauthenticated
                return "Verilerine erişilemedi. Çıkış yapıp yeniden giriş yapmayı dene."
            default:
                return "Kaydedilemedi. Tekrar dene."
            }
        }

        if nsError.domain == "FIRAuthErrorDomain" {
            switch nsError.code {
            case 17020: // networkError
                return "İnternet bağlantısı yok. Bağlantını kontrol edip tekrar dene."
            case 17005: // userDisabled
                return "Bu hesap devre dışı bırakılmış."
            case 17024: // userMismatch
                return "Farklı bir hesap seçtin. Oturum açtığın hesapla devam et."
            case 17006: // operationNotAllowed: sağlayıcı Firebase konsolunda kapalı
                return "Bu giriş yöntemi henüz açılmamış. Lütfen bize bildir. (Kod: 17006)"
            case 17012: // accountExistsWithDifferentCredential
                return "Bu e-postayla daha önce başka bir yöntemle giriş yapmışsın. O yöntemle devam et."
            default:
                return "Giriş yapılamadı. Tekrar dene. (Kod: \(nsError.code))"
            }
        }

        if nsError.domain == "HTTPError" {
            return "Sunucudan yanıt alınamadı. Daha sonra tekrar dene."
        }
        
        if nsError.domain == "DataError" {
            return "Veri işlenemedi. Tekrar dene."
        }
        
        if nsError.domain == "OpenLibrary" {
            if let message = nsError.userInfo[NSLocalizedDescriptionKey] as? String, !message.isEmpty {
                return message
            }
            return "Kitap detayları alınamadı."
        }
        
        if self is DecodingError {
            return "Veri işlenemedi. Tekrar dene."
        }

        // Ham sistem mesajları İngilizce ve teknik olduğundan gösterilmez
        return "Beklenmeyen bir hata oluştu. Tekrar dene."
    }
}
