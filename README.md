# BookTracker iOS (SwiftUI)

Okuduğun, okumak istediğin, şu an okuduğun ve yarım bıraktığın kitapları takip eden iOS uygulaması. Google veya Apple ile giriş yapılınca veriler Firebase Firestore'da kullanıcıya özel saklanır. Hesap açmadan kullanılırsa kitaplar cihazda kalır ve giriş yapılınca hesaba aktarılabilir.

## Ekranlar
- **Bugün:** Okunan kitap ve ilerlemesi, son 7 günün sayfaları, yıllık hedef, sıradaki kitaplar, son notlar.
- **Kütüphane:** Okunuyor / Okunacak / Okundu / Yarım listeleri; arama, sıralama, yıl/yazar/tür/etiket filtresi, sıra düzenleme, elle kitap ekleme.
- **Keşfet:** Kitap arama, barkod okutma, son aramalar, konular.
- **Detay:** Duruma göre işlemler, okuma günlüğü (sayfa, yüzde veya dakika), notlar ve alıntılar, puan ve yorum, öneriler.
- **Arkadaşlar:** İstekler, arkadaş kütüphaneleri, birlikte okuma, engelleme ve şikâyet.
- **Profil:** Geçmiş yıllarla istatistikler, paylaşılabilir yıl özeti, hedef, hatırlatma, CSV ile içe/dışa aktarma, hesap silme.
- **Widget ve Kestirmeler:** Ana ekranda okunan kitap, seri ve hedef; "BookTracker ile okuma ekle".

## Mimari (MVVM)
- **Services:** `LibraryService` (Firestore; misafirde `LocalLibraryService`), `AuthService` (Firebase Auth), `BookSearchService` (Google Books), `BookDetailProviding` (Open Library). Aramalar `Cached…` sarmalayıcılarıyla 15 dakika bellekte tutulur. Hepsi `AppServices` içinde kurulur.
- **ViewModels:** `LibraryViewModel` listelerin tek kaynağıdır ve ekranlar arasında paylaşılır; `SearchViewModel` hibrit aramayı, `BookDetailViewModel` detay ve önerileri yürütür.
- **Models:** `BookClass`, `BookListFilter` (ortak filtre/sıralama), `ReadingStats` (istatistikler), `ReadingEntryInput` (form doğrulama).

## Arkadaşlar
Kullanıcı adı ya da davet bağlantısıyla istek gönderilir. Paylaşım varsayılan olarak kapalıdır; açılırsa kabul edilen arkadaşlar listeleri görür. Arkadaşlar asıl kitap kayıtlarını değil, `sharedLibraries/{uid}` içindeki not ve yorum içermeyen özeti okur. Listelerin ilk 50 kitabı özet dokümanında, devamı 100'erlik `parts` dokümanlarındadır; yalnızca değişen parça yazılır. Paylaşım kapatılınca silinir.

Birlikte okuma `buddyReads` içindedir. İlerleme yüzdeyle tutulur; arkadaşın ileride yazdığı not uygulamada gizlenir, ama bu bir güvenlik sınırı değildir. Şikâyetler `reports` koleksiyonuna yazılır ve yalnızca Firebase konsolundan okunur.

Erişim kuralları `firestore.rules`, web sayfaları (gizlilik, destek, davet) `hosting/` içindedir. `main`'e girince `deploy-firebase.yml` ikisini de yayımlar; bunun için GitHub'da `FIREBASE_SERVICE_ACCOUNT` sırrı gerekir. Elle:
```bash
firebase deploy --only firestore:rules,hosting
```

## Arama
Önce Google Books denenir; sonuç yoksa veya hata olursa Open Library'ye geçilir. Kaynağın alaka sırası korunur, tercih edilen dildeki baskılar öne alınır; hiçbir sonuç dile göre elenmez.

Google Books anahtarı `Secrets.xcconfig` içinden okunur (örnek: `Secrets.example.xcconfig`). Dosya git'e girmez.

## Kurulum
```bash
open BookTracker-iOS.xcodeproj
```
Paketler (Firebase, GoogleSignIn) Swift Package Manager ile kendiliğinden iner.
En düşük sürüm iOS 17.6'dır. Firebase için `BookTracker-iOS/GoogleService-Info.plist` gerekir.

## TestFlight
`v1.1` gibi bir etiket gönderilince `testflight.yml` arşivler ve yükler; sürüm etiketten, derleme numarası çalışma sayısından gelir. GitHub'da `testflight` ortamına şu sırlar eklenir: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY` (.p8 içeriği), `GOOGLE_SERVICE_INFO_PLIST`, `GOOGLE_BOOKS_API_KEY`.

Elle yüklemek için `CURRENT_PROJECT_VERSION` değerini artır, ayarları denetle, sonra Product > Archive > Distribute App:
```bash
python3 scripts/prepare-testflight.py
```

## Testler
| Test | Çalıştırma |
|------|------------|
| Birim | `xcodebuild test -project BookTracker-iOS.xcodeproj -scheme BookTracker-iOS -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:BookTrackerTests` |
| Arayüz | Aynı komut, `-only-testing:BookTrackerUITests` |
| Güvenlik kuralları | `cd firestore-tests && npm ci && npm test` (Java 21 gerekir) |

`FirestoreIntegrationTests` yalnızca Firebase emülatörü açıkken çalışır, yoksa atlanır. Arayüz testleri uygulamayı `-UITest` argümanıyla bellek içi verilerle açar. CI bu testleri küçük/büyük ekran, açık/koyu tema, büyük yazı ve iOS 18'de çalıştırır; ekran görüntüleri `ekranlar-*` çıktılarındadır.

## Yol Haritası / TODO
- [ ] Çevrimdışı yazma: okuma girişi ve bitirme hesapla kullanımda internet ister (misafir modu çevrimdışı çalışır).
- [ ] Türkçe kitap kaynağı: herkese açık ve kullanım izni net bir katalog servisi bulunamadı; eksikler barkod, elle ekleme ve "Bilgileri düzelt" ile kapatılıyor.
- [ ] Listelerde toplu düzenleme.
- [ ] Servislerde async/await.
