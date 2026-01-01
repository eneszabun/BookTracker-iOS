# BookTracker iOS (SwiftUI)

Kitap koleksiyonunu kişiye özel yönetmek için SwiftUI ile geliştirilen iOS uygulaması. Google girişini, Google Books aramasını ve Firebase Firestore üzerinde “okundu” / “okunacak” listelerini kullanır.

## Genel Bakış
- **Kimlik:** Google Sign-In ile oturum açan kullanıcıya bağlı veriler.
- **Arama:** Google Books API üzerinden kitap arama; kapak, yazar, özet gösterimi.
- **Koleksiyonlar:** Firestore’da `users/{uid}/books` (okundu) ve `users/{uid}/wantToRead` (okunacak) koleksiyonları.
- **Detay:** Kitap kapakları ve özet, “daha fazla/az göster” ile kısaltılmış açıklama, durum ikonları (okundu / okunacak).
- **Tema:** Uygulama genelinde ortak tema renkleri ve kart/arama bileşenleri.

## Mimari
- **App / Managers:** Oturum ve uygulama başlangıç kurgusu (`BookTrackerApp`, `AppDelegate`, `UserSessionManager`).
- **Services:** GoogleBooksService (arama), FirebaseAuthService (kimlik), FirestoreService (okundu/okunacak CRUD).
- **ViewModels:** `BookViewModel` arama + Firestore senkronizasyonu; `AuthenticationViewModel`, `ProfileViewModel`.
- **Views / Components:** Ana tab yapısı (HomeView), kimlik akışı (Authentication/Login), liste ekranları (BooksView, WantToReadView), detay sayfası (BookDetailView), temel bileşenler (BookCardView, SearchBar).
- **Utilities:** Tema, sabitler, uzantılar.

## Veri Modeli
`BookClass` Google Books alanlarını içerir (başlık, yazarlar, açıklama, kapak URL’leri, rating, ISBN, sayfa vb.). Firestore’da doküman id’si olarak kitap id’si kullanılır; okundu ve okunacak listeleri kullanıcıya göre ayrı koleksiyonlarda tutulur.

## Özellik Notları
- Arama sheet’i ve liste ekranları kitap kartlarına dokunarak BookDetailView’i açar; ikonlar üzerinden okundu/okunacak durumları toggle edilir.
- Arama sonuçlarında dil/yıl/yazar filtreleri ve sıralama menüsü ile liste daraltılabilir.
- Kapak URL’leri http → https’e yükseltilir, kapak yoksa placeholder gösterilir.
- Açıklama metni varsayılan 3 satır; “Daha fazla/az göster” ile genişletilip daraltılabilir.

## Yol Haritası / TODO
### Sıralı hedefler
- [X] 1) Sağlam hata akışları: Auth / Firestore / Google Books çağrılarında kullanıcıya net uyarı, tekrar deneme ve boş durum görünümleri.
- [ ] 2) Offline destek: Firestore offline persistence + basit yerel önbellek (son aramalar / listeler) ve bağlantı durumu göstergesi.
- [ ] 3) Arama kalitesi: cihaz diline göre sonuç dili, sayfalama ve arama filtrelerinin kalıcı hale getirilmesi.
- [ ] 4) Kitap detay zenginleştirme: yayıncı/tür/sayfa sayısı doğruluğu, tarih formatı (“Mart 2024”), açıklamada daha fazla/az göster.
- [ ] 5) Koleksiyon yönetimi: listelerde gelişmiş filtreleme/sıralama ve toplu düzenleme akışları.
- [ ] 6) Profil ve istatistikler: okunan/okunacak sayıları, okuma hedefi, basit analytics.
- [ ] 7) Test ve raporlama: unit + UI testleri, crash/error raporlama.

### Open Library Arama Geliştirmeleri
- [ ] 8) API isteklerinde User-Agent header eklenmesi (rate limit koruma).
- [ ] 9) Sayfalama (pagination) desteği: offset/limit ile sonsuz scroll veya "Daha fazla yükle" butonu.
- [ ] 10) Subjects API entegrasyonu: kategori bazlı kitap keşfi (örn. "fiction", "history").
- [ ] 11) Authors API entegrasyonu: kitap detayında "Bu yazardan diğer kitaplar" önerisi.
- [ ] 12) Partner API ile ISBN bazlı doğrudan kitap eşleştirme (mevcut listedeki kitapların doğrulanması).
- [ ] 13) Arama sonuçlarında ek alanlar: ratings_average, first_publish_year, edition_count.
- [ ] 14) API düzeyinde sort parametresi kullanımı (new, old, rating, random vb.).
- [ ] 15) Detay sayfasında büyük kapak (-L.jpg) kullanımı.
- [ ] 16) OpenLibraryService için async/await refaktörü ve önbellek (cache) mekanizması.
