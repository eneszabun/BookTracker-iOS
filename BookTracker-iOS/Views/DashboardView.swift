import SwiftUI

struct DashboardView: View {
    @StateObject private var viewModel = BookViewModel()
    var onOpenLibrary: (() -> Void)? = nil
    var onOpenWantToRead: (() -> Void)? = nil
    var onOpenProfile: (() -> Void)? = nil
    
    /// Şu an okunuyor kitabı (öncelik: currentlyReading > wantToRead)
    private var featuredBook: BookClass? {
        viewModel.currentlyReadingBooks.first ?? viewModel.wantToReadBooks.first
    }
    
    /// Şu an okunuyor kitapları var mı?
    private var hasCurrentlyReading: Bool {
        !viewModel.currentlyReadingBooks.isEmpty
    }
    
    var body: some View {
        NavigationView {
            Group {
                if viewModel.isLoading {
                    ProgressView()
                        .tint(Theme.accentColor)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if let error = viewModel.errorMessage, !error.isEmpty {
                    ErrorStateView(
                        title: "Veriler yüklenemedi",
                        message: error,
                        action: retryLoad
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 24) {
                            header
                            currentlyReadingSection
                            statsSection
                            notesSection
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                        .padding(.bottom, 24)
                    }
                }
            }
            .background(Theme.backgroundColor.ignoresSafeArea())
        }
        .tint(Theme.accentColor)
        .onAppear {
            viewModel.loadAllCollections()
        }
        .alert("İşlem başarısız", isPresented: Binding(get: {
            viewModel.actionErrorMessage != nil
        }, set: { newValue in
            if !newValue {
                viewModel.actionErrorMessage = nil
            }
        })) {
            Button("Tamam", role: .cancel) { }
        } message: {
            Text(viewModel.actionErrorMessage ?? "")
        }
    }

    private func retryLoad() {
        viewModel.loadAllCollections()
    }
    
    private var header: some View {
        HStack(spacing: 14) {
            Button(action: { onOpenProfile?() }) {
                HStack(spacing: 14) {
                    ZStack(alignment: .bottomTrailing) {
                        Circle()
                            .fill(Theme.cardBackground)
                            .frame(width: 52, height: 52)
                            .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
                            .overlay(
                                Image(systemName: "person.fill")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 26, height: 26)
                                    .foregroundColor(Theme.primaryColor)
                            )
                        
                        Circle()
                            .fill(Theme.primaryColor)
                            .frame(width: 12, height: 12)
                            .overlay(
                                Circle()
                                    .stroke(Theme.cardBackground, lineWidth: 2)
                            )
                            .offset(x: 2, y: 2)
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Hoş geldin,")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.textSecondary)
                            .textCase(.uppercase)
                        Text("BookTracker")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(Theme.textPrimary)
                    }
                }
            }
            .buttonStyle(.plain)
            
            Spacer()
            
            Button(action: {}) {
                Image(systemName: "barcode.viewfinder")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Theme.cardBackground)
                    )
                    .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 4)
            }
        }
    }
    
    private var currentlyReadingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Şu An Okunuyor")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                if hasCurrentlyReading {
                    NavigationLink("Tümünü Gör") {
                        CurrentlyReadingView()
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.primaryColor)
                }
            }
            .padding(.horizontal, 4)
            
            if let book = featuredBook {
                NavigationLink {
                        BookDetailView(
                            book: book,
                            onAddRead: { viewModel.toggleRead(book) },
                            onAddWantToRead: { viewModel.toggleWantToRead(book) },
                            onUpdateRating: { rating in
                                viewModel.updateReadRating(for: book, rating: rating)
                            },
                            onUpdateReview: { review in
                                viewModel.updateReadReview(for: book, review: review)
                            },
                            isRead: viewModel.libraryBooks.contains(where: { $0.id == book.id }),
                            isWantToRead: viewModel.wantToReadBooks.contains(where: { $0.id == book.id }),
                            isCurrentlyReading: viewModel.currentlyReadingBooks.contains(where: { $0.id == book.id })
                        )
                        .onDisappear {
                            // Detay ekranında ilerleme değişmiş olabilir, geri dönünce tazele
                            viewModel.loadAllCollections()
                        }
                    } label: {
                    HStack(alignment: .top, spacing: 14) {
                        coverView(for: book)
                            .frame(width: 120)
                        
                        VStack(alignment: .leading, spacing: 10) {
                            Text(book.title)
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(Theme.textPrimary)
                                .lineLimit(2)
                            
                            if let author = book.authors.first {
                                Text(author)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(Theme.textSecondary)
                            }
                            
                            VStack(alignment: .leading, spacing: 6) {
                                let progress = progress(for: book)
                                HStack {
                                    Text("\(Int(progress * 100))%")
                                        .font(.system(size: 26, weight: .bold))
                                        .foregroundColor(Theme.textPrimary)
                                    Spacer()
                                    if let pages = book.pageCount, pages > 0 {
                                        Text("\(currentReadPages(for: book)) / \(pages) sayfa")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(Theme.textSecondary)
                                    }
                                }
                                
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule()
                                            .fill(Theme.backgroundColor.opacity(0.8))
                                            .frame(height: 10)
                                        Capsule()
                                            .fill(Theme.primaryColor)
                                            .frame(width: max(10, geo.size.width * progress), height: 10)
                                            .animation(.easeOut(duration: 0.5), value: progress)
                                    }
                                }
                                .frame(height: 10)
                            }
                            
                            Text("Okumayı Gir")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Theme.primaryColor)
                                .cornerRadius(14)
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(Theme.cardBackground)
                            .shadow(color: .black.opacity(0.08), radius: 16, x: 0, y: 10)
                    )
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Henüz eklenmiş kitap yok")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(Theme.textPrimary)
                    Text("Başlamak için kitap ara veya okunacak listene ekle.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Theme.textSecondary)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Theme.cardBackground)
                        .shadow(color: .black.opacity(0.05), radius: 12, x: 0, y: 8)
                )
            }
        }
    }
    
    private var statsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("İstatistikler")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(Theme.textPrimary)
                .padding(.horizontal, 4)
            
            HStack(spacing: 14) {
                statCard(
                    title: "Kütüphanem",
                    value: "\(viewModel.libraryBooks.count)",
                    badge: nil,
                    icon: "books.vertical.fill",
                    iconColor: .orange,
                    action: { onOpenLibrary?() }
                )
                
                statCard(
                    title: "Okunacak",
                    value: "\(viewModel.wantToReadBooks.count)",
                    badge: nil,
                    icon: "bookmark.fill",
                    iconColor: Theme.primaryColor,
                    action: { onOpenWantToRead?() }
                )
            }
        }
    }
    
    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Son Notlar")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(Theme.textPrimary)
                .padding(.horizontal, 4)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(noteEntries, id: \.self) { note in
                        VStack(alignment: .leading, spacing: 10) {
                            Image(systemName: "text.quote")
                                .font(.system(size: 30, weight: .semibold))
                                .foregroundColor(Theme.primaryColor.opacity(0.6))
                            Text(note)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(Theme.textPrimary)
                                .lineLimit(3)
                                .multilineTextAlignment(.leading)
                            
                            HStack {
                                Text("Not")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(Theme.textSecondary)
                                Spacer()
                                Text("Kitap")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(Theme.textTertiary)
                            }
                        }
                        .padding(16)
                        .frame(width: 240, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(Theme.cardBackground)
                                .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 6)
                        )
                    }
                }
                .padding(.horizontal, 4)
            }
        }
    }
    
    @ViewBuilder
    private func statCard(
        title: String,
        value: String,
        badge: String?,
        icon: String,
        iconColor: Color,
        action: (() -> Void)? = nil
    ) -> some View {
        let card = VStack(alignment: .leading, spacing: 10) {
            HStack {
                ZStack {
                    Circle()
                        .fill(Theme.backgroundColor)
                        .frame(width: 38, height: 38)
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(iconColor)
                }
                
                Spacer()
                
                if let badge {
                    Text(badge)
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Theme.primaryColor.opacity(0.14))
                        .foregroundColor(Theme.primaryColor)
                        .clipShape(Capsule())
                }
            }
            
            Text(title.uppercased())
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.textSecondary)
            
            Text(value)
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(Theme.textPrimary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Theme.cardBackground)
                .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 6)
        )
        
        if let action {
            Button(action: action) {
                card
            }
            .buttonStyle(.plain)
        } else {
            card
        }
    }
    
    private func coverView(for book: BookClass) -> some View {
        AsyncImage(url: book.displayImageURL) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .scaledToFill()
            case .failure:
                placeholderCover
            case .empty:
                ZStack {
                    placeholderCover
                    ProgressView()
                }
            @unknown default:
                placeholderCover
            }
        }
        .frame(maxHeight: 170)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.1), radius: 12, x: 0, y: 8)
    }
    
    private var placeholderCover: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Theme.backgroundColor)
            .overlay(
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundColor(Theme.primaryColor)
            )
    }
    
    private func progress(for book: BookClass) -> Double {
        guard let pageCount = book.pageCount, pageCount > 0 else { return 0 }
        let currentPage = book.currentPage ?? 0
        return min(Double(currentPage) / Double(pageCount), 1)
    }
    
    private func currentReadPages(for book: BookClass) -> Int {
        return book.currentPage ?? 0
    }
    
    private var noteEntries: [String] {
        if let book = featuredBook {
            let clean = book.description.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty {
                return [String(clean.prefix(140))]
            }
        }
        return [
            "\"Hayatın anlamı, onu yaşamaktır. Anın tadını çıkar.\"",
            "\"Kitaplar, başka hayatlara açılan en ucuz biletlerdir.\""
        ]
    }
}

#Preview {
    DashboardView()
}
