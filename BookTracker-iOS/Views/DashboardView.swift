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
        }
    }
    
    private var currentlyReadingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Şu An Okunuyor")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                NavigationLink("Tümünü Gör") {
                    CurrentlyReadingView()
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.primaryColor)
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
                                
                                ReadingProgressBarView(
                                    progress: progress,
                                    height: 10,
                                    fillColor: Theme.primaryColor,
                                    trackColor: Theme.backgroundColor.opacity(0.8),
                                    animated: true
                                )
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
    
    @ViewBuilder
    private var notesSection: some View {
        if !noteEntries.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Son Notlar")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                    .padding(.horizontal, 4)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(noteEntries) { note in
                            VStack(alignment: .leading, spacing: 10) {
                                Image(systemName: "text.quote")
                                    .font(.system(size: 30, weight: .semibold))
                                    .foregroundColor(Theme.primaryColor.opacity(0.6))
                                Text(note.text)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(Theme.textPrimary)
                                    .lineLimit(3)
                                    .multilineTextAlignment(.leading)

                                HStack {
                                    Text("Not")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(Theme.textSecondary)
                                    Spacer()
                                    Text(note.bookTitle)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(Theme.textTertiary)
                                        .lineLimit(1)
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
        BookCoverPlaceholder(
            cornerRadius: 18,
            fill: Theme.backgroundColor,
            iconColor: Theme.primaryColor,
            iconFont: .system(size: 26, weight: .semibold)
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
    
    /// Kullanıcının okuma günlüğünde yazdığı gerçek notlar (en yeni önce)
    private var noteEntries: [DashboardNote] {
        let allBooks = viewModel.currentlyReadingBooks + viewModel.libraryBooks
        let notes = allBooks.flatMap { book -> [DashboardNote] in
            (book.readingEntries ?? []).compactMap { entry in
                let trimmed = entry.note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !trimmed.isEmpty else { return nil }
                return DashboardNote(date: entry.date, text: trimmed, bookTitle: book.title)
            }
        }
        return notes.sorted { $0.date > $1.date }.prefix(6).map { $0 }
    }
}

/// Ana sayfa "Son Notlar" bölümü için okuma günlüğü notu
private struct DashboardNote: Identifiable {
    let id = UUID()
    let date: Date
    let text: String
    let bookTitle: String
}

#Preview {
    DashboardView()
}
