import SwiftUI

struct BookDetailView: View {
    let book: BookClass
    var onAddRead: (() -> Bool)?
    var onAddWantToRead: (() -> Bool)?
    var onUpdateRating: ((Int?) -> Void)?
    var onUpdateReview: ((String) -> Void)?
    var openLibraryDetail: OpenLibraryWorkDetail?
    @State private var isRead: Bool
    @State private var isWantToRead: Bool
    @State private var isDescriptionExpanded: Bool = false
    @State private var userRating: Int?
    @State private var reviewText: String
    @State private var detailDescription: String?
    @State private var detailSubjects: [String]?
    @State private var openLibraryCoverURL: URL?
    @State private var resolvedDetail: OpenLibraryWorkDetail?
    @State private var isLoadingDetail: Bool = false
    @State private var isShowingFullImage: Bool = false
    
    // Madde 11: Öneri bölümü
    @State private var authorBooks: [BookClass] = []
    @State private var similarBooks: [BookClass] = []
    @State private var isLoadingRecommendations: Bool = false
    
    private let openLibraryService = OpenLibraryService()
    
    init(
        book: BookClass,
        onAddRead: (() -> Bool)? = nil,
        onAddWantToRead: (() -> Bool)? = nil,
        onUpdateRating: ((Int?) -> Void)? = nil,
        onUpdateReview: ((String) -> Void)? = nil,
        isRead: Bool = false,
        isWantToRead: Bool = false,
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
                
                HStack(spacing: 12) {
                    if let onAddRead {
                        Button(action: {
                            let newState = onAddRead()
                            isRead = newState
                        }) {
                            VStack(spacing: 6) {
                                Image(systemName: isRead ? "checkmark.circle.fill" : "checkmark.circle")
                                    .font(.system(size: 22, weight: .semibold))
                                Text("Okundu")
                                    .font(.caption2)
                            }
                            .foregroundColor(isRead ? Theme.accentColor : Theme.buttonText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Theme.buttonBackground.opacity(0.5))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(isRead ? Theme.accentColor.opacity(0.5) : Theme.buttonBorder, lineWidth: 1.2)
                            )
                        }
                        .accessibilityLabel("Okundu")
                    }
                    
                    if let onAddWantToRead {
                        Button(action: {
                            let newState = onAddWantToRead()
                            isWantToRead = newState
                        }) {
                            VStack(spacing: 6) {
                                Image(systemName: isWantToRead ? "bookmark.fill" : "bookmark")
                                    .font(.system(size: 22, weight: .semibold))
                                Text("Okunacak")
                                    .font(.caption2)
                            }
                            .foregroundColor(isWantToRead ? Theme.accentColor : Theme.buttonText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Theme.buttonBackground.opacity(0.5))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(isWantToRead ? Theme.accentColor.opacity(0.5) : Theme.buttonBorder, lineWidth: 1.2)
                            )
                        }
                        .accessibilityLabel("Okumak istiyorum")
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
        onUpdateRating?(newRating)
    }
    
    private func saveReview() {
        ensureReadIfNeeded()
        let trimmed = reviewText.trimmingCharacters(in: .whitespacesAndNewlines)
        reviewText = trimmed
        onUpdateReview?(trimmed)
    }
    
    private func ensureReadIfNeeded() {
        guard !isRead else { return }
        isRead = true
    }
    
    private var placeholder: some View {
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
        if let url = openLibraryCoverURL ?? book.displayImageURL {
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
    
    // MARK: - Madde 11: Öneri bölümü
    @ViewBuilder
    private var recommendationsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Yazarın diğer kitapları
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
            
            // Benzer kitaplar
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
            
            // Yükleniyor göstergesi
            if isLoadingRecommendations && authorBooks.isEmpty && similarBooks.isEmpty {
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
    
    private func fetchRecommendations() {
        isLoadingRecommendations = true
        
        let group = DispatchGroup()
        
        // 1. Yazarın diğer kitaplarını çek
        if let authorKey = book.authorKey, !authorKey.isEmpty {
            group.enter()
            openLibraryService.fetchAuthorWorks(authorKey: authorKey, limit: 8) { result in
                DispatchQueue.main.async {
                    switch result {
                    case .success(let books):
                        // Mevcut kitabı hariç tut
                        self.authorBooks = books.filter { $0.id != self.book.id }.prefix(6).map { $0 }
                    case .failure:
                        break
                    }
                    group.leave()
                }
            }
        }
        
        // 2. Benzer kitapları çek (kategoriye göre)
        if let firstCategory = book.categories?.first, !firstCategory.isEmpty {
            group.enter()
            openLibraryService.fetchBooksBySubject(subject: firstCategory, limit: 10) { result in
                DispatchQueue.main.async {
                    switch result {
                    case .success(let books):
                        // Mevcut kitabı ve yazarın kitaplarını hariç tut
                        let authorBookIds = Set(self.authorBooks.map { $0.id })
                        self.similarBooks = books
                            .filter { $0.id != self.book.id && !authorBookIds.contains($0.id) }
                            .prefix(6)
                            .map { $0 }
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
