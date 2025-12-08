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
- Offline mod: bağlantı kopukluğu/bellekten okuma için kullanıcıya uyarı ve kısıtlı görünüm (listede kalacak).
- Kitap detay: yayıncı/tür alanları, sayfa sayısı doğruluğu; yayın tarihi “Mart 2024” formatı; açıklamada daha fazla/az göster.
- Google Books sonuç dili: cihaz diline göre Türkçe/İngilizce vb. otomatik dil tercih.
- Testler (unit + UI) ve hata raporlama eklemek.
- Profil ekranında istatistikler ve basit analytics.
