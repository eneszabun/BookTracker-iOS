# BookTracker - Swift/iOS Versiyonu

Flutter versiyonundan Swift/SwiftUI'ya dönüştürülmüş BookTracker uygulamasının iOS nativu versiyonu.

## Sistem Gereksinimleri

- macOS 12+
- Xcode 14+
- iOS 14.0+
- CocoaPods
- Swift 5.7+

## Kurulum

### 1. Bağımlılıkları Yükle

```bash
cd BookTracker-iOS
pod install
```

### 2. Firebase Yapılandırması

1. [Firebase Console](https://console.firebase.google.com) açın
2. Proje oluşturun veya var olan projeyi seçin
3. iOS uygulaması ekleyin
4. `GoogleService-Info.plist` dosyasını indirin
5. Xcode'da projeye sürükleyin

### 3. Google Books API

1. [Google Cloud Console](https://console.cloud.google.com) açın
2. Books API'yı etkinleştirin
3. API Key oluşturun
4. `Constants.swift` dosyasında API key'i güncelleyin

### 4. Google Sign-In Yapılandırması

Info.plist'e aşağıdakileri ekleyin:

```xml
<key>GIDClientID</key>
<string>YOUR_CLIENT_ID.apps.googleusercontent.com</string>
```

## Proje Yapısı

```
BookTracker-iOS/
├── App/
│   ├── BookTrackerApp.swift
│   └── AppDelegate.swift
├── Models/
│   ├── BookClass.swift
│   ├── CurrentUser.swift
│   └── UserProfile.swift
├── Views/
│   ├── RootView.swift
│   ├── LoginView.swift
│   ├── HomeView.swift
│   ├── BooksView.swift
│   ├── ProfileView.swift
│   ├── WantToReadView.swift
│   └── SettingsView.swift
├── Components/
│   ├── BookCardView.swift
│   └── SearchBar.swift
├── ViewModels/
│   ├── AuthenticationViewModel.swift
│   ├── BookViewModel.swift
│   └── ProfileViewModel.swift
├── Services/
│   ├── GoogleBooksService.swift
│   ├── FirebaseAuthService.swift
│   └── FirestoreService.swift
├── Utilities/
│   ├── Theme.swift
│   ├── Constants.swift
│   └── Extensions.swift
└── Managers/
    └── UserSessionManager.swift
```

## Ana Özellikler

✅ Google Sign-In ile kimlik doğrulama
✅ Firebase Firestore ile kitap depolama
✅ Google Books API'dan kitap arama
✅ Okunmak istenen listesi yönetimi
✅ Kullanıcı profili sayfası
✅ Kitap koleksiyonu yönetimi
✅ Şık Dark Mode desteği

## Geliştirilmesi Gereken Alanlar

- [ ] Unit testler yazılacak
- [ ] UI testler eklenecek
- [ ] Offline modu uygulanacak
- [ ] Kitap derecelendirme özelliği
- [ ] Sosyal paylaşım özellikleri
- [ ] Bildirim sistemi
- [ ] Arama filtresi iyileştirmesi

## Build & Run

```bash
# Xcode'da açın
open BookTracker-iOS.xcworkspace

# veya command line'dan
xcodebuild -workspace BookTracker-iOS.xcworkspace -scheme BookTracker-iOS -configuration Release -destination 'platform=iOS Simulator,name=iPhone 14'
```

## Firebase Veritabanı Yapısı

```
users/
├── {uid}/
│   ├── userName: string
│   ├── email: string
│   ├── profileImageURL: string
│   ├── createdAt: timestamp
│   ├── books/
│   │   └── {bookId}: BookClass
│   └── wantToRead/
│       └── {bookId}: BookClass
```

## Katkı Sağlama

1. Fork yapın
2. Feature branch oluşturun (`git checkout -b feature/AmazingFeature`)
3. Commit yapın (`git commit -m 'Add some AmazingFeature'`)
4. Push yapın (`git push origin feature/AmazingFeature`)
5. Pull Request açın

## Lisans

MIT License

## İletişim

Sorularınız için issue açın veya pull request gönderin.

---

**Not:** Orijinal Flutter versiyonundan aktarılan bu proje, tam işlevsellik için test edilmesi gerekir.
