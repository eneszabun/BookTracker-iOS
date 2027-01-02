# CLAUDE.md

Bu dosya, Claude Code (ve diğer yapay zeka asistanları) için proje rehberidir. Amaç: projeyi hızlıca kavrayıp, mevcut mimari ve konvansiyonlara uygun şekilde geliştirmeye devam edebilmek.

> Dil notu: Bu proje **Türkçe** geliştirilmektedir. Kod içi yorumlar, commit mesajları, kullanıcıya gösterilen tüm metinler ve asistan yanıtları Türkçe olmalıdır. Kod (değişken/fonksiyon/tip adları) İngilizce kalır.

---

## 1. Uygulama Ne İşe Yarar?

**BookTracker iOS**, kişisel kitap koleksiyonunu yönetmek için geliştirilen bir SwiftUI iOS uygulamasıdır. Temel işlevler:

- **Kimlik doğrulama:** Google veya Apple ile oturum açan kullanıcıya bağlı veriler.
- **Kitap arama:** Harici kitap API'leri üzerinden arama; kapak, yazar, açıklama, rating gösterimi.
- **Koleksiyonlar:** Kullanıcı bazlı dört liste:
  - **Okundu** (`read` / `books`)
  - **Okunacak** (`wantToRead`)
  - **Şu an okunuyor** (`currentlyReading`)
  - **Yarım** (`abandoned`)
- **Okuma takibi:** Sayfa ilerlemesi, okuma günlüğü (`ReadingEntry`), okuma tarihi, kullanıcı puanı ve incelemesi.
- **Detay ekranı:** Büyük kapak, kısaltılabilen açıklama ("daha fazla/az göster"), durum ikonları.
- **Tema:** Light/dark uyumlu ortak renk ve tipografi sistemi.

---

## 2. Teknoloji Yığını

| Katman | Teknoloji |
|--------|-----------|
| Dil | Swift |
| UI | SwiftUI |
| Minimum iOS | 17.6 |
| Mimari | MVVM (Model - ViewModel - View) |
| Bağımlılık yönetimi | **Swift Package Manager** |
| Kimlik | Firebase Auth + GoogleSignIn |
| Veritabanı | Firebase Firestore |
| Kitap verisi | Open Library API (aktif ana kaynak) + Google Books API |
| CI | GitHub Actions (`.github/workflows/build-ios.yml`) |
| LSP (VSCode) | sourcekit-lsp |

Paketler: `FirebaseAuth`, `FirebaseFirestore`, `FirebaseCrashlytics`, `FirebaseAnalyticsCore`, `GoogleSignIn`. `Package.resolved` git'tedir.

---

## 3. Proje Yapısı

```
BookTracker-iOS/
├── App/            # @main ve Firebase kurulumu
├── Managers/       # UserSessionManager (oturum, misafir), AppRouter (bağlantılar), ReminderManager, LanguagePreferenceManager
├── Models/         # BookClass, BookListFilter, ReadingStats, ReadingEntryInput
├── Services/       # AppServices (kurulum noktası), protokoller ve gerçek servisler
├── ViewModels/     # LibraryViewModel (ortak), SearchViewModel, BookDetailViewModel
├── Views/          # RootView, MainTabView, Today/Library/Discover/Profile, BookDetail, ReadingSheets, Welcome
├── Components/     # BookCover, BookRow/BookTile/BookShelf, BookFilterMenu, CommonViews
└── Utilities/      # Theme, Constants, Extensions, DateFormatting, UITestSupport (yalnızca DEBUG)
BookTrackerWidget/      # Ana ekran widget'ı; uygulamanın bıraktığı WidgetSnapshot'ı okur
hosting/                # Gizlilik, destek ve davet sayfaları (Firebase Hosting)
BookTrackerTests/       # Birim + Firestore emülatör testleri
BookTrackerUITests/     # Simülatör arayüz testleri
firestore-tests/        # Güvenlik kuralı testleri (Node)
```

Yeni Swift dosyaları `project.pbxproj`'a elle/Xcode'dan eklenmelidir; klasörler otomatik eşitlenmez.

---

## 4. Mimari Kurallar ve Konvansiyonlar

Yeni kod yazarken **mutlaka** aşağıdaki mevcut kalıplara uy:

### 4.1 MVVM
- **View'lar** yalnızca UI + ViewModel'e bağlanır. İş mantığı ve ağ çağrısı View içinde olmaz.
- **ViewModel'ler** `ObservableObject` olur, durumu `@Published` ile yayınlar. Örn. `LibraryViewModel`: dört listenin tek kaynağıdır, `MainTabView` oluşturur ve `environmentObject` ile paylaşır; ekranlar kendi kopyasını yaratmaz.
- **Service'ler** ağ/DB erişimini kapsüller; ViewModel'ler service'leri protokol üzerinden (`AppServices.shared`) çağırır.

### 4.2 Asenkron ve Hata Yönetimi
- Service'ler **completion-handler + `Result<T, Error>`** kalıbını kullanır (mevcut kod async/await değil callback tabanlı — tutarlılık için aynı kalıbı sürdür; async/await refaktörü ayrı bir TODO maddesidir).
- ViewModel'de UI güncellemeleri **her zaman** `DispatchQueue.main.async` içinde yapılır.
- `[weak self]` closure'larda bellek döngüsünü önlemek için kullanılır.
- Kullanıcıya gösterilecek hata mesajları **`error.userFacingMessage`** üzerinden üretilir (`Utilities/Extensions.swift`). Yeni hata türleri eklerken bu extension'ı genişlet; ekrana ham `localizedDescription` bastırma.
- ViewModel'de iki ayrı hata kanalı var: `errorMessage` (yükleme hataları, boş durum) ve `actionErrorMessage` (ekle/çıkar gibi aksiyon hataları). Bu ayrımı koru.

### 4.3 Firestore
- Yapı: `users/{uid}/{koleksiyon}` — koleksiyon adları `Constants.Firestore` altında (`books`, `wantToRead`, `currentlyReading`, `abandoned`).
- Doküman id'si olarak **`book.firestoreId`** kullanılır (id içindeki `/` karakteri `_` ile değiştirilir). Yeni CRUD eklerken bu güvenli id'yi kullan.
- Model <-> sözlük dönüşümü elle yapılır: `bookData(from:)` (yazma) ve `book(from:)` (okuma) fonksiyonları `FirestoreService` içinde. Yeni alan eklerken **her iki fonksiyonu da** güncelle, ayrıca `BookClass.CodingKeys`'i ve `firestore.rules` içindeki `isValidBook` alan listesini unutma; listede olmayan alan yazılırsa kayıt reddedilir.
- Arkadaşlık verisi `profiles`, `usernames`, `friendships`, `sharedLibraries`, `buddyReads`, `reports` koleksiyonlarındadır (`FirestoreSocialService`). Not ve yorum gibi özel alanları `SharedBook`'a ekleme; arkadaşlar yalnızca oradakini görür. Alan değişince `firestore.rules` ve `firestore-tests` de güncellenir.
- Tarihler Firestore'a `Timestamp` olarak yazılır/okunur.
- Firestore erişimi öncesi `userDocument()` ile oturum kontrolü yapılır; oturum yoksa `domain == "Auth"` NSError döndürülür.

### 4.4 Model (`BookClass`)
- `Identifiable`, `Codable`, `Equatable` (eşitlik `id` üzerinden).
- Değişiklikler immutable-copy yardımcılarıyla yapılır: `updatingUserMeta`, `updatingReadingProgress`, `addingReadingEntry`, `removingReadingEntry`, `startingReading`, `finishingReading`.
- Kapak URL'leri `displayImageURL` ile `http://` → `https://` yükseltilir (ATS uyumu). Yeni görsel gösteriminde bunu kullan.

### 4.5 Tema ve UI
- Renk için **her zaman `Theme`** renkleri (`Theme.primary`, `Theme.textPrimary`) ve Dynamic Type ile büyüyen sistem yazı stillerini (`.headline`, `.body`) kullan. Ekranlara sabit hex/punto gömme.
- Ortak UI sabitleri `Constants.UI` (`cornerRadius`, `controlRadius`, `spacing`).
- Kart görünümü için `.cardStyle()` view modifier'ı mevcut.
- Light/dark desteği için `Color.dynamic(light:dark:)` kullanılır. Büyük yazı boyutlarında yatay düzenler `dynamicTypeSize.isAccessibilitySize` ile dikeye döner.

### 4.6 Dil / Metin
- Kullanıcıya görünen tüm string'ler Türkçe.
- Kod yorumları Türkçe (mevcut kodda `// MARK:` başlıkları ve açıklamalar Türkçe).
- **Gereksiz/açıklayıcı yorum ekleme**; yorum yalnızca kolay anlaşılmayan niyeti/kısıtı açıklamalı.

---

## 5. Kurulum, Build ve Çalıştırma

> `BookTracker-iOS.xcodeproj` açılır; paketler kendiliğinden iner.

```bash
open BookTracker-iOS.xcodeproj
```

Komut satırından build (CI ile aynı):

```bash
xcodebuild -project BookTracker-iOS.xcodeproj \
  -scheme BookTracker-iOS \
  -configuration Release \
  -derivedDataPath build \
  -arch arm64 \
  clean build
```

- CI (`.github/workflows/build-ios.yml`) `main`/`develop` push ve PR'larında güvenlik kurallarını, birim + Firestore emülatör testlerini, Release derlemesini ve farklı cihaz/tema/yazı boyutlarında arayüz testlerini çalıştırır.
- Arayüz testleri `-UITest` argümanıyla bellek içi servisleri kullanır (`Utilities/UITestSupport.swift`). Yeni servis metodu eklersen `InMemoryLibraryService` / `InMemorySocialService`'i de güncelle.

---

## 6. Gizli Bilgiler ve Güvenlik

- `GoogleService-Info.plist` ve tüm `*.plist` **`.gitignore`'dadır** — commit edilmez. Firebase kurulumu için bu dosya lokal olarak gereklidir.
- `.env` / `.env.local` git'e girmez.
- Google Books anahtarı `Secrets.xcconfig` → Info.plist (`GoogleBooksAPIKey`) yoluyla okunur. Sırları asla kaynak koda gömme.
- `DerivedData/`, `build/` git'e girmez.
- Kullanım istatistiği varsayılan olarak kapalıdır; `Telemetry` olaylarına kitap adı, not ya da arama metni eklenmez.

---

## 7. Önemli Notlar ve Bilinen Tutarsızlıklar

- **Arama kaynağı:** `SearchViewModel` önce Google Books'u dener; sonuç boş/hatalıysa Open Library'ye düşer. Google `langRestrict`i kesin uygulamaz; tercih edilen dilde 3'ten az eser gelirse o dilde başlık ve yazar ayrıca aranır. Diğer dillerdeki sonuçlar elenmez, `otherLanguageBooks` içinde düğmeyle açılır.
- **Baskılar:** Aynı eserin baskıları `BookClass.mergingEditions` (`Models/BookEditions.swift`) ile tek sonuçta toplanır; `otherEditions` Firestore'a yazılmaz. Kapak seçimi kitabın bulunduğu her listede `imageLinks`'i değiştirir.
- **Kapaklar:** `AsyncImage` yerine `CoverImageLoader` (disk önbelleği, yeniden deneme) kullanılır; Open Library kapakları 2-3 saniyede gelir. Temsili kapak yalnızca kapak yoksa ya da inmezse gösterilir. Seçim ekranı yalnızca inmiş kapakları sunar, `looksLikeCover` taranmış iç sayfaları eler.
- **Sayfalama:** Yalnızca Open Library sonuçları sayfalıdır (`pageSize = 40`, `loadMoreIfNeeded()`).
- **Open Library kimlikleri:** Arama sonucunun `id`'si baskıya (`/books/OL…M`) ait olabilir; detaylar `openLibraryWorkKey` üzerinden çekilir.

---

## 8. Yol Haritası (README'den özet)

Güncel liste için `README.md`'deki "Yol Haritası / TODO" bölümüne bak.

---

## 9. Değişiklik Yaparken Kontrol Listesi

- [ ] MVVM sınırlarını koru (View'da iş mantığı yok).
- [ ] Service'lerde `Result` + completion kalıbı; ViewModel'de `DispatchQueue.main.async` ve `[weak self]`.
- [ ] Hata mesajları `userFacingMessage` üzerinden, Türkçe.
- [ ] `BookClass`'a alan eklersen: `CodingKeys` + `bookData(from:)` + `book(from:)` + `firestore.rules` dördünü de güncelle.
- [ ] Renk için `Theme`, sabitler için `Constants`.
- [ ] Firestore dokümanlarında `firestoreId` kullan.
- [ ] Sır gömme.
- [ ] Kullanıcıya görünen metin ve yorumlar Türkçe.
