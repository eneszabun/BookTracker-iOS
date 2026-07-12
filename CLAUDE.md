# CLAUDE.md

Bu dosya, Claude Code (ve diğer yapay zeka asistanları) için proje rehberidir. Amaç: projeyi hızlıca kavrayıp, mevcut mimari ve konvansiyonlara uygun şekilde geliştirmeye devam edebilmek.

> Dil notu: Bu proje **Türkçe** geliştirilmektedir. Kod içi yorumlar, commit mesajları, kullanıcıya gösterilen tüm metinler ve asistan yanıtları Türkçe olmalıdır. Kod (değişken/fonksiyon/tip adları) İngilizce kalır.

---

## 1. Uygulama Ne İşe Yarar?

**BookTracker iOS**, kişisel kitap koleksiyonunu yönetmek için geliştirilen bir SwiftUI iOS uygulamasıdır. Temel işlevler:

- **Kimlik doğrulama:** Google Sign-In ile oturum açan kullanıcıya bağlı veriler.
- **Kitap arama:** Harici kitap API'leri üzerinden arama; kapak, yazar, açıklama, rating gösterimi.
- **Koleksiyonlar:** Kullanıcı bazlı üç liste:
  - **Okundu** (`read` / `books`)
  - **Okunacak** (`wantToRead`)
  - **Şu an okunuyor** (`currentlyReading`)
- **Okuma takibi:** Sayfa ilerlemesi, okuma günlüğü (`ReadingEntry`), okuma tarihi, kullanıcı puanı ve incelemesi.
- **Detay ekranı:** Büyük kapak, kısaltılabilen açıklama ("daha fazla/az göster"), durum ikonları.
- **Tema:** Light/dark uyumlu ortak renk ve tipografi sistemi.

---

## 2. Teknoloji Yığını

| Katman | Teknoloji |
|--------|-----------|
| Dil | Swift |
| UI | SwiftUI |
| Minimum iOS | 15.0 |
| Mimari | MVVM (Model - ViewModel - View) |
| Bağımlılık yönetimi | **CocoaPods** (SPM değil) |
| Kimlik | Firebase Auth + GoogleSignIn |
| Veritabanı | Firebase Firestore |
| Depolama | Firebase Storage |
| Kitap verisi | Open Library API (aktif ana kaynak) + Google Books API |
| CI | GitHub Actions (`.github/workflows/build-ios.yml`) |
| LSP (VSCode) | sourcekit-lsp |

Podfile bağımlılıkları: `Firebase/Core`, `Firebase/Auth`, `Firebase/Firestore`, `Firebase/Storage`, `GoogleSignIn` (`use_frameworks! :linkage => :static`).

---

## 3. Proje Yapısı

```
BookTracker-iOS/
├── App/            # Uygulama girişi ve yaşam döngüsü
│   ├── BookTrackerApp.swift   # @main; UserSessionManager environment object
│   └── AppDelegate.swift      # Firebase/GoogleSignIn kurulumu
├── Managers/       # Oturum ve tercih yöneticileri
│   ├── UserSessionManager.swift
│   └── LanguagePreferenceManager.swift
├── Models/         # Veri modelleri (Codable struct'lar)
│   ├── BookClass.swift        # Ana kitap modeli + ReadingStatus, ReadingEntry
│   ├── CurrentUser.swift
│   └── UserProfile.swift
├── Services/       # Ağ ve veri servisleri
│   ├── GoogleBooksService.swift
│   ├── OpenLibraryService.swift
│   ├── FirebaseAuthService.swift
│   └── FirestoreService.swift     # Okundu/okunacak/okunuyor CRUD (singleton: .shared)
├── ViewModels/     # ObservableObject'ler
│   ├── BookViewModel.swift
│   ├── AuthenticationViewModel.swift
│   └── ProfileViewModel.swift
├── Views/          # Ekranlar
│   ├── RootView.swift, HomeView.swift, AuthenticationView.swift, LoginView.swift
│   ├── BooksView.swift, LibraryView.swift, WantToReadView.swift, CurrentlyReadingView.swift
│   ├── DashboardView.swift, BookDetailView.swift, ProfileView.swift, SettingsView.swift
├── Components/     # Yeniden kullanılabilir bileşenler
│   ├── BookCardView.swift, SearchBar.swift, BookFilterBar.swift, ErrorStateView.swift
└── Utilities/      # Yardımcılar
    ├── Theme.swift        # Renk + tipografi (light/dark)
    ├── Constants.swift    # API URL/anahtar, Firestore koleksiyon adları, UI sabitleri
    └── Extensions.swift   # Color(hex:), View.cardStyle(), Error.userFacingMessage
```

---

## 4. Mimari Kurallar ve Konvansiyonlar

Yeni kod yazarken **mutlaka** aşağıdaki mevcut kalıplara uy:

### 4.1 MVVM
- **View'lar** yalnızca UI + ViewModel'e bağlanır. İş mantığı ve ağ çağrısı View içinde olmaz.
- **ViewModel'ler** `ObservableObject` olur, durumu `@Published` ile yayınlar. Örn. `BookViewModel`.
- **Service'ler** ağ/DB erişimini kapsüller; ViewModel'ler service'leri çağırır.

### 4.2 Asenkron ve Hata Yönetimi
- Service'ler **completion-handler + `Result<T, Error>`** kalıbını kullanır (mevcut kod async/await değil callback tabanlı — tutarlılık için aynı kalıbı sürdür; async/await refaktörü ayrı bir TODO maddesidir).
- ViewModel'de UI güncellemeleri **her zaman** `DispatchQueue.main.async` içinde yapılır.
- `[weak self]` closure'larda bellek döngüsünü önlemek için kullanılır.
- Kullanıcıya gösterilecek hata mesajları **`error.userFacingMessage`** üzerinden üretilir (`Utilities/Extensions.swift`). Yeni hata türleri eklerken bu extension'ı genişlet; ekrana ham `localizedDescription` bastırma.
- ViewModel'de iki ayrı hata kanalı var: `errorMessage` (yükleme hataları, boş durum) ve `actionErrorMessage` (ekle/çıkar gibi aksiyon hataları). Bu ayrımı koru.

### 4.3 Firestore
- Yapı: `users/{uid}/{koleksiyon}` — koleksiyon adları `Constants.Firestore` altında (`books`, `wantToRead`, `currentlyReading`).
- Doküman id'si olarak **`book.firestoreId`** kullanılır (id içindeki `/` karakteri `_` ile değiştirilir). Yeni CRUD eklerken bu güvenli id'yi kullan.
- Model <-> sözlük dönüşümü elle yapılır: `bookData(from:)` (yazma) ve `book(from:)` (okuma) fonksiyonları `FirestoreService` içinde. Yeni alan eklerken **her iki fonksiyonu da** güncelle, ayrıca `BookClass.CodingKeys`'i unutma.
- Tarihler Firestore'a `Timestamp` olarak yazılır/okunur.
- Firestore erişimi öncesi `userDocument()` ile oturum kontrolü yapılır; oturum yoksa `domain == "Auth"` NSError döndürülür.

### 4.4 Model (`BookClass`)
- `Identifiable`, `Codable`, `Equatable` (eşitlik `id` üzerinden).
- Değişiklikler immutable-copy yardımcılarıyla yapılır: `updatingUserMeta`, `updatingReadingProgress`, `addingReadingEntry`.
- Kapak URL'leri `displayImageURL` ile `http://` → `https://` yükseltilir (ATS uyumu). Yeni görsel gösteriminde bunu kullan.

### 4.5 Tema ve UI
- Renk ve font için **her zaman `Theme`** kullan (ör. `Theme.primaryColor`, `Theme.textPrimary`, `Theme.headline()`). Sabit hex/renk gömme.
- Ortak UI sabitleri `Constants.UI` (`cornerRadius`, `shadowRadius`).
- Kart görünümü için `.cardStyle()` view modifier'ı mevcut.
- Light/dark desteği için `Color.dynamic(light:dark:)` kalıbı (`Theme.swift` içinde private extension).

### 4.6 Dil / Metin
- Kullanıcıya görünen tüm string'ler Türkçe.
- Kod yorumları Türkçe (mevcut kodda `// MARK:` başlıkları ve açıklamalar Türkçe).
- **Gereksiz/açıklayıcı yorum ekleme**; yorum yalnızca kolay anlaşılmayan niyeti/kısıtı açıklamalı.

---

## 5. Kurulum, Build ve Çalıştırma

> Bağımlılıklar CocoaPods ile yönetilir. **Her zaman `.xcworkspace` dosyasını aç**, `.xcodeproj`'i değil.

```bash
# Bağımlılıkları kur
pod install

# Xcode workspace'i aç
open BookTracker-iOS.xcworkspace
```

Komut satırından build (CI ile aynı):

```bash
xcodebuild -workspace BookTracker-iOS.xcworkspace \
  -scheme BookTracker-iOS \
  -configuration Release \
  -derivedDataPath build \
  -arch arm64 \
  clean build
```

- CI, `main` ve `develop` dallarına push/PR'da `macos-latest` üzerinde build alır.
- **Test hedefi henüz yok** (unit/UI testleri TODO listesinde madde 7). Test eklerken bunu göz önünde bulundur.

---

## 6. Gizli Bilgiler ve Güvenlik

- `GoogleService-Info.plist` ve tüm `*.plist` **`.gitignore`'dadır** — commit edilmez. Firebase kurulumu için bu dosya lokal olarak gereklidir.
- `.env` / `.env.local` git'e girmez.
- ⚠️ **Bilinen sorun:** Google Books API anahtarı şu an `Constants.swift` içinde hardcoded. Yeni sır ekleme; mümkünse bu anahtarı yapılandırma dosyasına/gizli tutulan bir kaynağa taşımayı öner (yeni sırları asla kaynak koda gömme).
- `Pods/`, `Podfile.lock`, `DerivedData/`, `build/` git'e girmez.

---

## 7. Önemli Notlar ve Bilinen Tutarsızlıklar

- **Arama kaynağı:** `BookViewModel`, README'deki hibrit stratejiye uygun şekilde önce Google Books'u dener; sonuç boş/hatalıysa Open Library'ye düşer (`fetchSearchResults` → `fetchFromOpenLibrary`). Dil davranışı **yumuşak önceliklendirme**dir: hiçbir sonuç dile göre elenmez, yalnızca `LanguagePreferenceManager.shared.preferredLanguage3` ile eşleşenler `prioritizedByPreferredLanguage` içinde öne alınır. Ayrı bir `BookSearchService` katmanı yoktu/kaldırıldı — orkestrasyon doğrudan `BookViewModel` içinde yapılır.
- **Sayfalama:** Open Library araması offset/limit ile sayfalıdır (`pageSize = 40`), `hasMoreResults` ve `loadMoreResults()` ile sonsuz scroll destekli.
- **Detay cache:** `BookViewModel.detailCache` yalnızca Open Library `work` detayları için bellek içi geçici önbellektir.

---

## 8. Yol Haritası (README'den özet)

Tamamlanan: hata akışları, User-Agent header, sayfalama, kategori/yazar filtresi, Authors/Subjects/Partner API entegrasyonu, ek metadata alanları, büyük kapak.

Bekleyen (öncelikli):
1. Offline destek (Firestore offline persistence + yerel önbellek + bağlantı göstergesi).
2. Arama kalitesi (cihaz diline göre sonuç, kalıcı filtreler).
3. Kitap detay zenginleştirme (yayıncı/tür/sayfa doğruluğu, tarih formatı).
4. Koleksiyon yönetimi (gelişmiş filtre/sıralama, toplu düzenleme).
5. Profil ve istatistikler (okuma hedefi, basit analytics).
6. Test ve raporlama (unit + UI test, crash/error raporlama).
7. `OpenLibraryService` için async/await refaktörü + cache.

Detaylı ve güncel liste için `README.md`'deki "Yol Haritası / TODO" bölümüne bak.

---

## 9. Değişiklik Yaparken Kontrol Listesi

- [ ] MVVM sınırlarını koru (View'da iş mantığı yok).
- [ ] Service'lerde `Result` + completion kalıbı; ViewModel'de `DispatchQueue.main.async` ve `[weak self]`.
- [ ] Hata mesajları `userFacingMessage` üzerinden, Türkçe.
- [ ] `BookClass`'a alan eklersen: `CodingKeys` + `bookData(from:)` + `book(from:)` üçünü de güncelle.
- [ ] Renk/font için `Theme`, sabitler için `Constants`.
- [ ] Firestore dokümanlarında `firestoreId` kullan.
- [ ] Sır gömme; `.xcworkspace` üzerinden build al.
- [ ] Kullanıcıya görünen metin ve yorumlar Türkçe.
