import SwiftUI
import FirebaseAuth

struct BookDetailView: View {
    let book: BookClass
    var onAddRead: (() -> Bool)?
    var onAddWantToRead: (() -> Bool)?
    var onUpdateRating: ((Int?) -> Void)?
    var onUpdateReview: ((String) -> Void)?
    var openLibraryDetail: OpenLibraryWorkDetail?
    @State private var isRead: Bool
    @State private var isWantToRead: Bool
    @State private var currentPage: Int
    @State private var readingEntries: [ReadingEntry]
    @State private var isDescriptionExpanded: Bool = false
    @State private var userRating: Int?
    @State private var reviewText: String
    @State private var detailDescription: String?
    @State private var detailSubjects: [String]?
    @State private var openLibraryCoverURL: URL?
    @State private var resolvedDetail: OpenLibraryWorkDetail?
    @State private var isLoadingDetail: Bool = false
    @State private var isShowingFullImage: Bool = false
    
    // Öneri bölümü (Open Library)
    @State private var similarBooks: [BookClass] = []  // Benzer isimli kitaplar
    @State private var authorBooks: [BookClass] = []   // Yazarın diğer kitapları
    @State private var isLoadingRecommendations: Bool = false
    
    // Okundu tarih seçimi
    @State private var showReadDatePicker: Bool = false
    @State private var selectedReadDate: Date = Date()
    
    // Şu an okunuyor
    @State private var isCurrentlyReading: Bool = false
    @State private var showReadingEntrySheet: Bool = false
    
    private let openLibraryService = OpenLibraryService()
    
    /// Mevcut kullanıcı ID'si
    private var currentUserId: String? {
        Auth.auth().currentUser?.uid
    }
    
    init(
        book: BookClass,
        onAddRead: (() -> Bool)? = nil,
        onAddWantToRead: (() -> Bool)? = nil,
        onUpdateRating: ((Int?) -> Void)? = nil,
        onUpdateReview: ((String) -> Void)? = nil,
        isRead: Bool = false,
        isWantToRead: Bool = false,
        isCurrentlyReading: Bool = false,
        openLibraryDetail: OpenLibraryWorkDetail? = nil
    ) {
        self.book = book
        self.onAddRead = onAddRead
        self.onAddWantToRead = onAddWantToRead
        self.onUpdateRating = onUpdateRating
        self.onUpdateReview = onUpdateReview
        self.openLibraryDetail = openLibraryDetail
        _isRead = State(initialValue: isRead)
        _isWantToRead = State(initialValue: isWantToRead)
        _isCurrentlyReading = State(initialValue: isCurrentlyReading)
        _currentPage = State(initialValue: book.currentPage ?? 0)
        _readingEntries = State(initialValue: book.readingEntries ?? [])
        _resolvedDetail = State(initialValue: openLibraryDetail)
        _userRating = State(initialValue: book.userRating)
        _reviewText = State(initialValue: book.userReview ?? "")
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 14) {
                    coverView
                        .frame(width: 120, height: 180)
                        .background(Theme.buttonBackground.opacity(0.5))
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Theme.buttonBorder, lineWidth: 1)
                        )
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text(book.title)
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(Theme.textPrimary)
                        
                        if !book.authors.isEmpty {
                            Text(book.authors.joined(separator: ", "))
                                .font(Theme.body())
                                .foregroundColor(Theme.textSecondary)
                        }
                        
                        if let rating = book.averageRating {
                            HStack(spacing: 6) {
                                Image(systemName: "star.fill")
                                    .foregroundColor(Theme.accentColor)
                                Text(String(format: "%.1f", rating))
                                    .foregroundColor(Theme.textPrimary)
                            }
                        }
                        
                        if let formattedDate = formattedPublishedDate() {
                            Text("Yayın tarihi: \(formattedDate)")
                                .foregroundColor(Theme.textSecondary)
                                .font(Theme.caption())
                        }
                        
                        if let publisher = book.publisher, !publisher.isEmpty {
                            Text("Yayıncı: \(publisher)")
                                .foregroundColor(Theme.textSecondary)
                                .font(Theme.caption())
                        }
                        
                        if let subject = detailSubjects?.first, !subject.isEmpty {
                            Text("Tür: \(subject)")
                                .foregroundColor(Theme.textSecondary)
                                .font(Theme.caption())
                        } else if let categories = book.categories, let first = categories.first, !first.isEmpty {
                            Text("Tür: \(first)")
                                .foregroundColor(Theme.textSecondary)
                                .font(Theme.caption())
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                let descriptionValue = detailDescription?.trimmingCharacters(in: .whitespacesAndNewlines)
                let fallbackDescription = sanitizedDescription(book.description)
                let resolvedDescription = (descriptionValue?.isEmpty == false ? descriptionValue : nil) ?? (fallbackDescription.isEmpty ? nil : fallbackDescription) ?? (isLoadingDetail ? "Yükleniyor..." : nil)
                
                if let descriptionText = resolvedDescription {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(descriptionText)
                            .font(Theme.body())
                            .foregroundColor(Theme.textPrimary)
                            .lineLimit(isDescriptionExpanded ? nil : 3)
                        
                        if !(detailDescription ?? book.description).isEmpty {
                            Button(isDescriptionExpanded ? "Daha az göster" : "Daha fazla göster...") {
                                withAnimation { isDescriptionExpanded.toggle() }
                            }
                            .font(.caption)
                            .foregroundColor(Theme.accentColor)
                        }
                    }
                }
                
                // Durum butonları
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        // Okunuyor butonu
                        StatusButton(
                            icon: "book.fill",
                            text: "Okunuyor",
                            isActive: isCurrentlyReading,
                            color: .orange
                        ) {
                            handleAddCurrentlyReading()
                        }
                        
                        // Okundu butonu - tarih seçimi ile
                        StatusButton(
                            icon: "checkmark.circle.fill",
                            text: "Okundu",
                            isActive: isRead,
                            color: Theme.accentColor
                        ) {
                            if isRead {
                                handleAddRead() // Kaldır
                            } else {
                                showReadDatePicker = true // Tarih seçimi aç
                            }
                        }
                        
                        // Okunacak butonu
                        StatusButton(
                            icon: "bookmark.fill",
                            text: "Okunacak",
                            isActive: isWantToRead,
                            color: .purple
                        ) {
                            handleAddWantToRead()
                        }
                    }
                    
                    // Okunuyor ise ilerleme göster
                    if isCurrentlyReading {
                        ReadingProgressBar(
                            currentPage: currentPage,
                            totalPages: book.pageCount ?? 0,
                            onAddProgress: { showReadingEntrySheet = true }
                        )
                    }
                    
                    // Okundu tarihi göster
                    if isRead, let readDate = book.readDate {
                        HStack {
                            Image(systemName: "calendar.badge.checkmark")
                                .font(.caption)
                                .foregroundColor(Theme.textSecondary)
                            Text(readDateText(readDate))
                                .font(.caption)
                                .foregroundColor(Theme.textSecondary)
                        }
                        .padding(.top, 4)
                    }
                }
                
                ratingSection
                
                // Madde 11 & 13: Öneri bölümleri
                recommendationsSection
            }
            .padding()
        }
        .background(Theme.backgroundColor.ignoresSafeArea())
        .navigationTitle("Kitap Detayı")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            applyOpenLibraryDetail(resolvedDetail)
            fetchOpenLibraryDetailIfNeeded()
            fetchRecommendations()
        }
        .fullScreenCover(isPresented: $isShowingFullImage) {
            NavigationView {
                ZStack {
                    fullImageBackdrop
                    if let url = fullImageURL {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .padding()
                                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .shadow(radius: 12)
                            case .failure:
                                placeholder
                            case .empty:
                                ProgressView()
                                    .tint(Theme.accentColor)
                            @unknown default:
                                placeholder
                            }
                        }
                    } else {
                        placeholder
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Kapat") { isShowingFullImage = false }
                            .foregroundColor(Theme.accentColor)
                    }
                }
            }
        }
        .sheet(isPresented: $showReadDatePicker) {
            ReadDatePickerSheet(
                selectedDate: $selectedReadDate,
                onSave: {
                    handleMarkAsRead(date: selectedReadDate)
                    showReadDatePicker = false
                },
                onCancel: {
                    showReadDatePicker = false
                }
            )
            .presentationDetents([.height(320)])
        }
        .sheet(isPresented: $showReadingEntrySheet) {
            ReadingEntrySheet(
                book: book,
                currentPage: currentPage,
                onSave: { pagesRead, note in
                    handleAddReadingEntry(pagesRead: pagesRead, note: note)
                    showReadingEntrySheet = false
                },
                onCancel: {
                    showReadingEntrySheet = false
                }
            )
            .presentationDetents([.height(350)])
        }
    }
    
    private func readDateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.dateFormat = "MMMM yyyy"
        return "Okundu: \(formatter.string(from: date))"
    }
    
    private var ratingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Değerlendirme")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(Theme.textPrimary)
            
            HStack(spacing: 6) {
                ForEach(1...5, id: \.self) { value in
                    Button(action: { setRating(value) }) {
                        Image(systemName: (userRating ?? 0) >= value ? "star.fill" : "star")
                            .foregroundColor(Theme.accentColor)
                            .font(.system(size: 20))
                    }
                    .buttonStyle(.plain)
                }
            }
            
            if !isRead {
                Text("Puan veya yorum eklersen kitap okundu olarak işaretlenir.")
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary)
            }
            
            Text("Yorum")
                .font(.caption)
                .foregroundColor(Theme.textSecondary)
            
            ZStack(alignment: .topLeading) {
                TextEditor(text: $reviewText)
                    .frame(minHeight: 90)
                    .padding(8)
                    .background(Theme.buttonBackground)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Theme.buttonBorder, lineWidth: 1)
                    )
                
                if reviewText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("Kısa bir yorum yaz...")
                        .foregroundColor(Theme.textTertiary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 16)
                }
            }
            
            Button("Yorumu Kaydet") {
                saveReview()
            }
            .font(.system(size: 14, weight: .semibold))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Theme.primaryColor)
            .foregroundColor(.white)
            .cornerRadius(10)
        }
    }
    
    private func setRating(_ value: Int) {
        ensureReadIfNeeded()
        let newRating = userRating == value ? nil : value
        userRating = newRating
        handleUpdateRating(newRating)
    }
    
    private func saveReview() {
        ensureReadIfNeeded()
        let trimmed = reviewText.trimmingCharacters(in: .whitespacesAndNewlines)
        reviewText = trimmed
        handleUpdateReview(trimmed)
    }
    
    private func ensureReadIfNeeded() {
        guard !isRead else { return }
        isRead = true
    }
    
    // MARK: - Okundu/Okunacak İşlemleri
    
    /// Okundu butonuna basıldığında çağrılır
    private func handleAddRead() {
        if let onAddRead {
            // Callback varsa (ana sayfadan gelindi)
            let newState = onAddRead()
            isRead = newState
        } else {
            // Callback yoksa (öneri kitaplarından gelindi) - doğrudan Firestore işlemi
            guard currentUserId != nil else { return }
            
            if isRead {
                // Zaten okundu listesinde, kaldır
                FirestoreService.shared.removeBook(book.id) { result in
                    if case .success = result {
                        DispatchQueue.main.async {
                            self.isRead = false
                        }
                    }
                }
            } else {
                // Okundu listesine ekle
                FirestoreService.shared.addBook(book) { result in
                    if case .success = result {
                        DispatchQueue.main.async {
                            self.isRead = true
                            self.isWantToRead = false // Okunacaktan kaldır
                        }
                    }
                }
            }
        }
    }
    
    /// Okunacak butonuna basıldığında çağrılır
    private func handleAddWantToRead() {
        if let onAddWantToRead {
            // Callback varsa (ana sayfadan gelindi)
            let newState = onAddWantToRead()
            isWantToRead = newState
        } else {
            // Callback yoksa (öneri kitaplarından gelindi) - doğrudan Firestore işlemi
            guard currentUserId != nil else { return }
            
            if isWantToRead {
                // Zaten okunacak listesinde, kaldır
                FirestoreService.shared.removeBookFromWantToRead(book.id) { result in
                    if case .success = result {
                        DispatchQueue.main.async {
                            self.isWantToRead = false
                        }
                    }
                }
            } else {
                // Okunacak listesine ekle
                FirestoreService.shared.addBookToWantToRead(book) { result in
                    if case .success = result {
                        DispatchQueue.main.async {
                            self.isWantToRead = true
                        }
                    }
                }
            }
        }
    }
    
    /// Yorum/rating güncellemesini işle (öneri kitapları için)
    private func handleUpdateRating(_ rating: Int?) {
        if let onUpdateRating {
            onUpdateRating(rating)
        } else {
            guard currentUserId != nil else { return }
            FirestoreService.shared.updateReadMeta(
                for: book,
                rating: rating,
                updateRating: true,
                review: nil,
                updateReview: false
            ) { _ in }
        }
    }
    
    private func handleUpdateReview(_ review: String) {
        if let onUpdateReview {
            onUpdateReview(review)
        } else {
            guard currentUserId != nil else { return }
            FirestoreService.shared.updateReadMeta(
                for: book,
                rating: nil,
                updateRating: false,
                review: review,
                updateReview: true
            ) { _ in }
        }
    }
    
    /// Şu an okunuyor butonuna basıldığında çağrılır
    private func handleAddCurrentlyReading() {
        guard currentUserId != nil else { return }
        
        if isCurrentlyReading {
            // Listeden kaldır
            FirestoreService.shared.removeFromCurrentlyReading(book.id) { result in
                if case .success = result {
                    DispatchQueue.main.async {
                        self.isCurrentlyReading = false
                    }
                }
            }
        } else {
            // Listeye ekle
            FirestoreService.shared.addToCurrentlyReading(book) { result in
                if case .success = result {
                    DispatchQueue.main.async {
                        self.isCurrentlyReading = true
                        self.isWantToRead = false
                        self.currentPage = 0
                        self.readingEntries = []
                    }
                }
            }
            // Okunacak listesinden kaldır
            FirestoreService.shared.removeBookFromWantToRead(book.id) { _ in }
        }
    }
    
    /// Kitabı tarih ile okundu olarak işaretle
    private func handleMarkAsRead(date: Date) {
        guard currentUserId != nil else { return }
        
        FirestoreService.shared.markAsRead(book, readDate: date) { result in
            if case .success = result {
                DispatchQueue.main.async {
                    self.isRead = true
                    self.isCurrentlyReading = false
                    self.isWantToRead = false
                }
            }
        }
    }
    
    /// Okuma günlüğüne giriş ekle
    private func handleAddReadingEntry(pagesRead: Int, note: String?) {
        guard currentUserId != nil else { return }

        // Firestore'a giden hesaplama, view ilk açıldığındaki sabit `book` yerine
        // bu oturumda birikmiş güncel currentPage/readingEntries üzerinden yapılmalı;
        // aksi halde aynı oturumda ikinci bir giriş öncekini geçersiz kılar.
        let baseBook = book.updatingReadingProgress(currentPage: currentPage, readingEntries: readingEntries)

        FirestoreService.shared.addReadingEntry(for: baseBook, pagesRead: pagesRead, note: note) { result in
            DispatchQueue.main.async {
                if case .success(let updatedBook) = result {
                    self.currentPage = updatedBook.currentPage ?? self.currentPage
                    self.readingEntries = updatedBook.readingEntries ?? self.readingEntries
                    // Sayfa sayısına ulaşıldıysa Firestore otomatik olarak okundu listesine taşımıştır
                    if updatedBook.readingStatus == .read {
                        self.isRead = true
                        self.isCurrentlyReading = false
                    }
                }
            }
        }
    }
}

// MARK: - Yardımcı View'lar

/// Durum butonu
private struct StatusButton: View {
    let icon: String
    let text: String
    let isActive: Bool
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: isActive ? icon : icon.replacingOccurrences(of: ".fill", with: ""))
                    .font(.system(size: 18, weight: .semibold))
                Text(text)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundColor(isActive ? color : Theme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isActive ? color.opacity(0.15) : Theme.buttonBackground.opacity(0.5))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isActive ? color.opacity(0.5) : Theme.buttonBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// Okuma ilerleme çubuğu
private struct ReadingProgressBar: View {
    let currentPage: Int
    let totalPages: Int
    let onAddProgress: () -> Void
    
    private var progress: Double {
        guard totalPages > 0 else { return 0 }
        return min(Double(currentPage) / Double(totalPages), 1.0)
    }
    
    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text("\(currentPage) / \(totalPages > 0 ? "\(totalPages)" : "?") sayfa")
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary)
                
                Spacer()
                
                if totalPages > 0 {
                    Text("%\(Int(progress * 100))")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(Theme.accentColor)
                }
            }
            
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Theme.buttonBackground)
                        .frame(height: 8)
                    
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Theme.accentColor)
                        .frame(width: geo.size.width * progress, height: 8)
                }
            }
            .frame(height: 8)
            
            Button {
                onAddProgress()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 12))
                    Text("Okuma Girişi Ekle")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundColor(Theme.accentColor)
            }
        }
        .padding(10)
        .background(Theme.cardBackground)
        .cornerRadius(10)
    }
}

/// Okuma tarihi seçici sheet
private struct ReadDatePickerSheet: View {
    @Binding var selectedDate: Date
    let onSave: () -> Void
    let onCancel: () -> Void
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text("Bu kitabı ne zaman okudunuz?")
                    .font(.headline)
                    .foregroundColor(Theme.textPrimary)
                
                DatePicker(
                    "Okuma Tarihi",
                    selection: $selectedDate,
                    in: ...Date(),
                    displayedComponents: [.date]
                )
                .datePickerStyle(.wheel)
                .labelsHidden()
                
                Spacer()
            }
            .padding()
            .background(Theme.backgroundColor)
            .navigationTitle("Okuma Tarihi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("İptal") { onCancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") { onSave() }
                        .fontWeight(.semibold)
                }
            }
        }
    }
}

/// Okuma girişi sheet
private struct ReadingEntrySheet: View {
    let book: BookClass
    let currentPage: Int
    let onSave: (Int, String?) -> Void
    let onCancel: () -> Void

    @State private var pagesRead: String = ""
    @State private var note: String = ""

    private var totalPages: Int { book.pageCount ?? 0 }

    /// Toplam sayfa biliniyorsa kalan sayfa sayısı (aşılmasını engellemek için)
    private var remainingPages: Int? {
        guard totalPages > 0 else { return nil }
        return max(0, totalPages - currentPage)
    }

    private var enteredPages: Int? {
        guard let value = Int(pagesRead), value > 0 else { return nil }
        return value
    }

    private var exceedsTotal: Bool {
        guard let remaining = remainingPages, let entered = enteredPages else { return false }
        return entered > remaining
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                // Mevcut durum
                VStack(spacing: 4) {
                    Text(book.title)
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)

                    Text(totalPages > 0 ? "Mevcut: \(currentPage) / \(totalPages) sayfa" : "Mevcut: \(currentPage). sayfa")
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                }

                Divider()

                // Sayfa girişi
                VStack(alignment: .leading, spacing: 8) {
                    Text("Kaç sayfa okudunuz?")
                        .font(.subheadline)
                        .foregroundColor(Theme.textSecondary)

                    TextField("Sayfa sayısı", text: $pagesRead)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)

                    if exceedsTotal, let remaining = remainingPages {
                        Text("En fazla \(remaining) sayfa girebilirsin (toplam \(totalPages) sayfa).")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
                
                // Not
                VStack(alignment: .leading, spacing: 8) {
                    Text("Not (opsiyonel)")
                        .font(.subheadline)
                        .foregroundColor(Theme.textSecondary)
                    
                    TextField("Düşünceleriniz...", text: $note)
                        .textFieldStyle(.roundedBorder)
                }
                
                Spacer()
            }
            .padding()
            .background(Theme.backgroundColor)
            .navigationTitle("Okuma Girişi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("İptal") { onCancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        if let pages = enteredPages, !exceedsTotal {
                            onSave(pages, note.isEmpty ? nil : note)
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(enteredPages == nil || exceedsTotal)
                }
            }
        }
    }
}

// MARK: - BookDetailView Private Helpers
private extension BookDetailView {
    var placeholder: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Theme.buttonBackground.opacity(0.5))
            .overlay(
                Image(systemName: "book.closed.fill")
                    .foregroundColor(Theme.textSecondary)
                    .font(.title2)
            )
    }
    
    private func formattedPublishedDate() -> String? {
        let raw = book.publishedDate
        guard !raw.isEmpty else { return nil }
        
        let formats = ["yyyy-MM-dd", "yyyy-MM", "yyyy"]
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        
        for format in formats {
            formatter.dateFormat = format
            if let date = formatter.date(from: raw) {
                let display = DateFormatter()
                display.locale = Locale.current
                display.dateFormat = "MMMM yyyy"
                return display.string(from: date)
            }
        }
        
        return raw
    }
    
    @ViewBuilder
    private var coverView: some View {
        // Madde 15: Büyük kapak kullanımı (-L.jpg)
        if let url = largeCoverURL {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                        .clipped()
                case .failure:
                    placeholder
                case .empty:
                    ProgressView()
                        .tint(Theme.accentColor)
                @unknown default:
                    placeholder
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .onTapGesture {
                if fullImageURL != nil {
                    isShowingFullImage = true
                }
            }
        } else {
            placeholder
        }
    }
    
    /// Madde 15: Büyük kapak URL'si (-L.jpg suffix)
    private var largeCoverURL: URL? {
        // 1. Open Library büyük kapak (öncelikli)
        if let openURL = openLibraryCoverURL {
            return openURL
        }
        
        // 2. Kitabın mevcut URL'sini büyük kapağa dönüştür
        if let originalURL = book.displayImageURL {
            let urlString = originalURL.absoluteString
            
            // Open Library formatı: -S.jpg, -M.jpg, -L.jpg
            if urlString.contains("openlibrary.org") || urlString.contains("covers.openlibrary.org") {
                let largeURL = urlString
                    .replacingOccurrences(of: "-S.jpg", with: "-L.jpg")
                    .replacingOccurrences(of: "-M.jpg", with: "-L.jpg")
                return URL(string: largeURL)
            }
            
            // Google Books formatı: zoom=1 (small), zoom=2 (medium), zoom=3 (large)
            if urlString.contains("books.google") {
                var largeURL = urlString
                    .replacingOccurrences(of: "zoom=1", with: "zoom=3")
                    .replacingOccurrences(of: "zoom=2", with: "zoom=3")
                // edge=curl kaldır (daha temiz görünüm)
                largeURL = largeURL.replacingOccurrences(of: "&edge=curl", with: "")
                return URL(string: largeURL)
            }
            
            return originalURL
        }
        
        return nil
    }
    
    private func applyOpenLibraryDetail() {
        guard let detail = openLibraryDetail else { return }
        
        if let desc = detail.description?.text, !desc.isEmpty {
            detailDescription = sanitizedDescription(desc)
        }
        
        if let subjects = detail.subjects, !subjects.isEmpty {
            detailSubjects = subjects
        }
        
        if let coverId = detail.covers?.first {
            let urlString = "https://covers.openlibrary.org/b/id/\(coverId)-L.jpg"
            openLibraryCoverURL = URL(string: urlString)
        }
    }
    
    private func applyOpenLibraryDetail(_ detail: OpenLibraryWorkDetail?) {
        guard let detail else { return }
        resolvedDetail = detail
        if let desc = detail.description?.text, !desc.isEmpty {
            detailDescription = sanitizedDescription(desc)
        }
        if let subjects = detail.subjects, !subjects.isEmpty {
            detailSubjects = subjects
        }
        if let coverId = detail.covers?.first {
            let urlString = "https://covers.openlibrary.org/b/id/\(coverId)-L.jpg"
            openLibraryCoverURL = URL(string: urlString)
        }
    }
    
    private var fullImageURL: URL? {
        if let openURL = openLibraryCoverURL {
            return openURL
        }
        if let thumb = book.displayImageURL {
            let str = thumb.absoluteString.replacingOccurrences(of: "-M.jpg", with: "-L.jpg")
            return URL(string: str) ?? thumb
        }
        return nil
    }
    
    @ViewBuilder
    private var fullImageBackdrop: some View {
        if let url = fullImageURL {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                        .blur(radius: 30)
                        .opacity(0.35)
                        .ignoresSafeArea()
                default:
                    Theme.backgroundColor.ignoresSafeArea()
                }
            }
        } else {
            Theme.backgroundColor.ignoresSafeArea()
        }
    }
    
    private func sanitizedDescription(_ text: String) -> String {
        let separator = "-----"
        if let range = text.range(of: separator) {
            let trimmed = text[..<range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private func fetchOpenLibraryDetailIfNeeded() {
        guard resolvedDetail == nil, book.id.contains("OL") else { return }
        isLoadingDetail = true
        openLibraryService.fetchWorkDetails(workKey: book.id) { result in
            DispatchQueue.main.async {
                self.isLoadingDetail = false
                switch result {
                case .success(let detail):
                    applyOpenLibraryDetail(detail)
                case .failure:
                    break
                }
            }
        }
    }
    
    // MARK: - Öneri bölümü (Open Library)
    @ViewBuilder
    private var recommendationsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 1. Benzer kitaplar (başlık bazlı)
            if !similarBooks.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Benzer Kitaplar")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Theme.textPrimary)
                    
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(similarBooks) { recommendedBook in
                                NavigationLink(destination: BookDetailView(book: recommendedBook)) {
                                    RecommendationCard(book: recommendedBook)
                                }
                            }
                        }
                    }
                }
            }
            
            // 2. Yazarın diğer kitapları
            if !authorBooks.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Bu Yazardan Diğer Kitaplar")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Theme.textPrimary)
                    
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(authorBooks) { recommendedBook in
                                NavigationLink(destination: BookDetailView(book: recommendedBook)) {
                                    RecommendationCard(book: recommendedBook)
                                }
                            }
                        }
                    }
                }
            }
            
            // Yükleniyor göstergesi
            if isLoadingRecommendations && similarBooks.isEmpty && authorBooks.isEmpty {
                HStack {
                    Spacer()
                    ProgressView()
                        .tint(Theme.accentColor)
                    Text("Öneriler yükleniyor...")
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                    Spacer()
                }
                .padding(.vertical, 8)
            }
        }
        .padding(.top, 8)
    }
    
    /// Önerileri Open Library üzerinden çeker (tek kaynak)
    private func fetchRecommendations() {
        isLoadingRecommendations = true
        
        let group = DispatchGroup()
        
        // 1) Benzer kitaplar: konu/subject üzerinden
        if let subject = (detailSubjects?.first ?? book.categories?.first)?.trimmingCharacters(in: .whitespacesAndNewlines),
           !subject.isEmpty {
            group.enter()
            openLibraryService.fetchBooksBySubject(subject: subject, limit: 8) { result in
                DispatchQueue.main.async {
                    switch result {
                    case .success(let books):
                        self.similarBooks = books.filter { $0.id != self.book.id }.prefix(6).map { $0 }
                    case .failure:
                        break
                    }
                    group.leave()
                }
            }
        }
        
        // 2) Yazarın diğer kitapları: authorKey üzerinden
        if let authorKey = book.authorKey?.trimmingCharacters(in: .whitespacesAndNewlines), !authorKey.isEmpty {
            group.enter()
            openLibraryService.fetchAuthorWorks(authorKey: authorKey, limit: 8) { result in
                DispatchQueue.main.async {
                    switch result {
                    case .success(let books):
                        let excludeIds = Set(self.similarBooks.map { $0.id }).union([self.book.id])
                        self.authorBooks = books.filter { !excludeIds.contains($0.id) }.prefix(6).map { $0 }
                    case .failure:
                        break
                    }
                    group.leave()
                }
            }
        }
        
        group.notify(queue: .main) {
            self.isLoadingRecommendations = false
        }
    }
}

// MARK: - Öneri Kartı
private struct RecommendationCard: View {
    let book: BookClass
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Kapak
            if let url = book.displayImageURL {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    case .failure, .empty:
                        placeholderView
                    @unknown default:
                        placeholderView
                    }
                }
                .frame(width: 80, height: 120)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                placeholderView
                    .frame(width: 80, height: 120)
            }
            
            // Başlık
            Text(book.title)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(Theme.textPrimary)
                .lineLimit(2)
                .frame(width: 80, alignment: .leading)
            
            // Yazar
            if let author = book.authors.first {
                Text(author)
                    .font(.caption2)
                    .foregroundColor(Theme.textSecondary)
                    .lineLimit(1)
                    .frame(width: 80, alignment: .leading)
            }
            
            // Rating (varsa)
            if let rating = book.ratingsAverage ?? book.averageRating {
                HStack(spacing: 2) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 9))
                        .foregroundColor(Theme.accentColor)
                    Text(String(format: "%.1f", rating))
                        .font(.caption2)
                        .foregroundColor(Theme.textSecondary)
                }
            }
        }
    }
    
    private var placeholderView: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Theme.buttonBackground.opacity(0.5))
            .overlay(
                Image(systemName: "book.closed.fill")
                    .foregroundColor(Theme.textSecondary)
                    .font(.title3)
            )
    }
}
