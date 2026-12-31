# BookTracker iOS (SwiftUI)

Okuduğun, okumak istediğin ve şu an okuduğun kitapları takip eden iOS uygulaması. Google veya Apple ile giriş yapılır; veriler Firebase Firestore'da kullanıcıya özel saklanır.

## Ekranlar
- **Bugün:** Okunan kitap ve ilerlemesi, son 7 günün sayfaları, yıllık hedef, sıradaki kitaplar, son notlar.
- **Kütüphane:** Okunuyor / Okunacak / Okundu listeleri; arama, sıralama, yıl/yazar/tür filtresi.
- **Keşfet:** Kitap arama, son aramalar, konular.
- **Detay:** Duruma göre işlemler, okuma günlüğü, puan ve yorum, künye, öneriler.
- **Profil:** Yıllık özet, hedef, görünüm, arama dili, çıkış ve hesap silme.

## Mimari (MVVM)
- **Services:** `LibraryService` (Firestore), `AuthService` (Firebase Auth), `BookSearchService` (Google Books), `BookDetailProviding` (Open Library). Hepsi `AppServices` içinde kurulur.
- **ViewModels:** `LibraryViewModel` listelerin tek kaynağıdır ve ekranlar arasında paylaşılır; `SearchViewModel` hibrit aramayı, `BookDetailViewModel` detay ve önerileri yürütür.
- **Models:** `BookClass`, `BookListFilter` (ortak filtre/sıralama), `ReadingStats` (istatistikler), `ReadingEntryInput` (form doğrulama).

## Arkadaşlar
Kullanıcı adıyla istek gönderilir; kabul edilince iki taraf birbirinin Okunuyor, Okunacak ve Okundu listelerini görür. Arkadaşlar asıl kitap kayıtlarını değil, `sharedLibraries/{uid}` içindeki not ve yorum içermeyen özeti okur. Özet, listeler değiştikçe uygulama tarafından yenilenir; paylaşım kapatılınca silinir.

Erişim kuralları `firestore.rules` içindedir ve değiştiğinde yayımlanmalıdır:
```bash
firebase deploy --only firestore:rules
```

## Arama
Önce Google Books denenir; sonuç yoksa veya hata olursa Open Library'ye geçilir. Kaynağın alaka sırası korunur, tercih edilen dildeki baskılar öne alınır; hiçbir sonuç dile göre elenmez.

Google Books anahtarı `Secrets.xcconfig` içinden okunur (örnek: `Secrets.example.xcconfig`). Dosya git'e girmez.

## Kurulum
```bash
pod install
open BookTracker-iOS.xcworkspace
```
En düşük sürüm iOS 17.6'dır. Firebase için `BookTracker-iOS/GoogleService-Info.plist` gerekir.

## TestFlight
Firebase ve API anahtarı ayarlarını denetle, sonra Xcode'da **Any iOS Device** hedefiyle Product > Archive > Distribute App:
```bash
python3 scripts/prepare-testflight.py
```

## Testler
| Test | Çalıştırma |
|------|------------|
| Birim | `xcodebuild test -workspace BookTracker-iOS.xcworkspace -scheme BookTracker-iOS -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:BookTrackerTests` |
| Arayüz | Aynı komut, `-only-testing:BookTrackerUITests` |
| Güvenlik kuralları | `cd firestore-tests && npm ci && npm test` (Java 21 gerekir) |

`FirestoreIntegrationTests` yalnızca Firebase emülatörü açıkken çalışır, yoksa atlanır. Arayüz testleri uygulamayı `-UITest` argümanıyla bellek içi verilerle açar. CI bu testleri küçük/büyük ekran, açık/koyu tema, büyük yazı ve iOS 18'de çalıştırır; ekran görüntüleri `ekranlar-*` çıktılarındadır.

## Yol Haritası / TODO
### Sıralı hedefler
- [X] 1) Sağlam hata akışları: Auth / Firestore / Google Books çağrılarında kullanıcıya net uyarı, tekrar deneme ve boş durum görünümleri.
- [ ] 2) Offline destek: bağlantı durumu göstergesi (Firestore önbelleği ve son aramalar hazır; okuma girişi ve bitirme internet ister).
- [ ] 3) Arama kalitesi: cihaz diline göre sonuç dili, sayfalama ve arama filtrelerinin kalıcı hale getirilmesi.
- [X] 4) Kitap detay zenginleştirme: yayıncı/tür/sayfa sayısı doğruluğu, tarih formatı (“Mart 2024”), açıklamada daha fazla/az göster.
- [ ] 5) Koleksiyon yönetimi: listelerde gelişmiş filtreleme/sıralama ve toplu düzenleme akışları.
- [X] 6) Profil ve istatistikler: okunan/okunacak sayıları, okuma hedefi, basit analytics.
- [ ] 7) Raporlama: crash/error raporlama (birim, emülatör ve arayüz testleri hazır).

### Open Library Arama Geliştirmeleri
- [X] 8) API isteklerinde User-Agent header eklenmesi (rate limit koruma).
- [X] 9) Sayfalama (pagination) desteği: offset/limit ile sonsuz scroll veya "Daha fazla yükle" butonu.
- [X] 10) Kategori filtresi: arama sonuçlarında kategori bazlı filtreleme (subjects alanından).
- [X] 11) Authors API entegrasyonu: kitap detayında "Bu yazardan diğer kitaplar" ve "Benzer Kitaplar" önerisi.
- [ ] 12) ISBN/barkod ile doğrudan kitap ekleme (kullanılmayan `fetchBookByISBN` kaldırıldı; ISBN arama kutusuna yazılabilir).
- [X] 13) Arama sonuçlarında ek alanlar: ratings_average, first_publish_year, edition_count.
- [X] 14) Yazar filtresi: arama sonuçlarında yazar bazlı filtreleme ve sıralama.
- [X] 15) Detay sayfasında büyük kapak (-L.jpg) kullanımı.
- [ ] 16) OpenLibraryService için async/await refaktörü ve önbellek (cache) mekanizması.
- [X] 17) Hibrit arama stratejisi: Google Books birincil, Open Library fallback, yumuşak dil önceliklendirme (SearchViewModel).
