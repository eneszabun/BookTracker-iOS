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

    var userFacingMessage: String {
        if let urlError = self as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
                return "İnternet bağlantısı yok. Lütfen bağlantınızı kontrol edip tekrar deneyin."
            case .timedOut:
                return "Bağlantı zaman aşımına uğradı. Lütfen tekrar deneyin."
            case .cannotFindHost, .cannotConnectToHost:
                return "Sunucuya bağlanılamadı. Daha sonra tekrar deneyin."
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
        
        if let serviceError = self as? FirestoreServiceError, let message = serviceError.errorDescription {
            return message
        }

        if nsError.domain == "FIRFirestoreErrorDomain" {
            switch nsError.code {
            case 4, 14: // deadlineExceeded, unavailable: transaction'lar çevrimdışıyken çalışmaz
                return "Bu işlem için internet bağlantısı gerekiyor. Lütfen bağlantınızı kontrol edip tekrar deneyin."
            case 7, 16: // permissionDenied, unauthenticated
                return "Verilerine erişilemedi. Çıkış yapıp yeniden giriş yapmayı dene."
            default:
                return "Kaydedilemedi. Lütfen tekrar deneyin."
            }
        }

        if nsError.domain == "FIRAuthErrorDomain" {
            switch nsError.code {
            case 17020: // networkError
                return "İnternet bağlantısı yok. Lütfen bağlantınızı kontrol edip tekrar deneyin."
            case 17005: // userDisabled
                return "Bu hesap devre dışı bırakılmış."
            case 17024: // userMismatch
                return "Farklı bir hesap seçtin. Oturum açtığın hesapla devam et."
            default:
                return "Giriş yapılamadı. Lütfen tekrar deneyin."
            }
        }

        if nsError.domain == "HTTPError" {
            return "Sunucudan yanıt alınamadı. Lütfen daha sonra tekrar deneyin."
        }
        
        if nsError.domain == "DataError" {
            return "Veri işlenemedi. Lütfen tekrar deneyin."
        }
        
        if nsError.domain == "OpenLibrary" {
            if let message = nsError.userInfo[NSLocalizedDescriptionKey] as? String, !message.isEmpty {
                return message
            }
            return "Kitap detayları alınamadı."
        }
        
        if self is DecodingError {
            return "Veri işlenemedi. Lütfen tekrar deneyin."
        }

        // Ham sistem mesajları İngilizce ve teknik olduğundan gösterilmez
        return "Beklenmeyen bir hata oluştu. Lütfen tekrar deneyin."
    }
}
