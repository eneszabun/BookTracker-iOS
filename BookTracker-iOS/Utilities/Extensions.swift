import SwiftUI
import Foundation
import UIKit

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let scanner = Scanner(string: hex)
        var rgbValue: UInt64 = 0
        
        scanner.scanHexInt64(&rgbValue)
        
        let r = (rgbValue & 0xff0000) >> 16
        let g = (rgbValue & 0xff00) >> 8
        let b = rgbValue & 0xff
        
        self.init(red: Double(r) / 0xff, green: Double(g) / 0xff, blue: Double(b) / 0xff)
    }
}

extension View {
    func cardStyle() -> some View {
        self
            .padding()
            .background(Color(.systemBackground))
            .cornerRadius(Constants.UI.cornerRadius)
            .shadow(radius: Constants.UI.shadowRadius)
    }
}

extension UIApplication {
    func endEditing() {
        sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

extension Error {
    var userFacingMessage: String {
        if let urlError = self as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost:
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
        
        // Transaction'lar çevrimdışıyken çalışmaz (14: unavailable)
        if nsError.domain == "FIRFirestoreErrorDomain", nsError.code == 14 {
            return "Bu işlem için internet bağlantısı gerekiyor. Lütfen bağlantınızı kontrol edip tekrar deneyin."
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
        
        let message = nsError.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        return message.isEmpty ? "Beklenmeyen bir hata oluştu." : message
    }
}
