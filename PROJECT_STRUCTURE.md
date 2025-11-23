# BookTracker-iOS Proje Yapısı

## Hiyerarşi

```
BookTracker-iOS/
├── BookTracker-iOS/
│   ├── App/
│   │   ├── BookTrackerApp.swift           # Ana uygulama giriş noktası
│   │   └── AppDelegate.swift              # Firebase ve 3rd-party konfigürasyonu
│   │
│   ├── Models/
│   │   ├── BookClass.swift                # Kitap veri modeli + Google Books API desteği
│   │   ├── CurrentUser.swift              # Aktif kullanıcı durumu (ObservableObject)
│   │   └── UserProfile.swift              # Kullanıcı profil veri modeli
│   │
│   ├── Views/
│   │   ├── RootView.swift                 # Giriş/Çıkış mantığı (Auth kontrolü)
│   │   ├── AuthenticationView.swift       # Giriş ekranı öncesi ön sayfa
│   │   ├── LoginView.swift                # Google Sign-In ile giriş ekranı
│   │   ├── HomeView.swift                 # Tab bar navigasyonu
│   │   ├── BooksView.swift                # Kullanıcı kitap koleksiyonu + arama
│   │   ├── ProfileView.swift              # Kullanıcı profili ve istatistikleri
│   │   ├── WantToReadView.swift           # Okunmak istenen kitaplar listesi
│   │   └── SettingsView.swift             # Uygulama ayarları ve çıkış
│   │
│   ├── Components/
│   │   ├── BookCardView.swift             # Kitap kartı UI bileşeni
│   │   └── SearchBar.swift                # Arama çubuğu bileşeni
│   │
│   ├── ViewModels/
│   │   ├── AuthenticationViewModel.swift  # Google Sign-In mantığı
│   │   ├── BookViewModel.swift            # Kitap arama, yükleme ve yönetimi
│   │   └── ProfileViewModel.swift         # Profil verisi yükleme
│   │
│   ├── Services/
│   │   ├── GoogleBooksService.swift       # Google Books API entegrasyonu
│   │   ├── FirebaseAuthService.swift      # Firebase Authentication servisi
│   │   └── FirestoreService.swift         # Firestore veritabanı operasyonları
│   │
│   ├── Utilities/
│   │   ├── Theme.swift                    # Renk ve typography tanımları
│   │   ├── Constants.swift                # Sabitler (API URLs, collection adları vb.)
│   │   └── Extensions.swift               # View ve Color extensionları
│   │
│   └── Managers/
│       └── UserSessionManager.swift       # Oturum yönetimi ve auth durumu
│
├── Podfile                                # CocoaPods bağımlılıkları
├── README.md                              # Proje dokümantasyonu
└── .gitignore                             # Git ignore kuralları
```

## Dosya Açıklamaları

### App Layer
- **BookTrackerApp.swift**: @main ile işaretlenen entry point, environmentObject setup
- **AppDelegate.swift**: Firebase.configure() ve Google Sign-In URL handling

### Models Layer
- **BookClass**: Codable, Identifiable protokolleri implement eder
- **CurrentUser**: Published properties ile state management
- **UserProfile**: Firestore ile uyumlu veri modeli

### Views Layer
- Herbir view MVVM pattern'ı takip eder
- @EnvironmentObject ile state share edilir
- Preview'lar testler için included

### Components Layer
- Reusable SwiftUI bileşenleri
- BookCardView: Horizontal layout ile kitap gösterimi
- SearchBar: Debouncing ve clearing özellikleri

### ViewModels Layer
- @Published properties ile reactivity
- Completion handler patterns
- Error handling built-in

### Services Layer
- API integration (Google Books, Firebase)
- URLSession kullanımı
- Codable patterns

### Utilities Layer
- Global theme constants
- Helper extensions
- App-wide constants

### Managers Layer
- UserSessionManager: Single point of truth for auth state

## Veri Akışı

1. **Giriş**: LoginView → AuthenticationViewModel → UserSessionManager
2. **Kitap Arama**: SearchBar → BooksView → BookViewModel → GoogleBooksService
3. **Profil Yükleme**: ProfileView → ProfileViewModel → FirestoreService
4. **Ürün Saklama**: BooksView → BookViewModel → FirestoreService

## Bağımlılıklar

```
Firebase/Core
Firebase/Auth
Firebase/Firestore
Firebase/Storage
Firebase/RealtimeDatabase
GoogleSignIn
```

## Sonraki Adımlar

- [ ] Xcode project dosyalarını oluştur
- [ ] Git repository'ye commit et
- [ ] Firebase config dosyalarını ekle
- [ ] Unit/UI testleri yaz
- [ ] App Store'da yayınla
