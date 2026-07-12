import SwiftUI

struct LibraryView: View {
    @StateObject private var viewModel = BookViewModel()
    @State private var searchText: String = ""
    @State private var sortOption: BookSortOption = .newest
    @State private var yearFilter: BookYearFilter = .all
    @State private var selectedAuthor: String?
    @State private var selectedCategory: String?
    
    /// Şu an okunan kitapların id'leri (kütüphanede ayrı etiketle gösterilir)
    private var currentlyReadingIds: Set<String> {
        Set(viewModel.currentlyReadingBooks.map { $0.id })
    }

    /// Okundu listesi + şu an okunuyor listesi (aynı kitap iki yerde birden görünmesin diye tekilleştirilir)
    private var mergedBooks: [BookClass] {
        let readingIds = currentlyReadingIds
        let finished = viewModel.libraryBooks.filter { !readingIds.contains($0.id) }
        return viewModel.currentlyReadingBooks + finished
    }

    // Kütüphanedeki kitaplardan benzersiz yazarlar (en fazla 10 tane)
    private var availableAuthors: [String] {
        let allAuthors = mergedBooks.flatMap { $0.authors }
        var seen = Set<String>()
        var unique: [String] = []
        for author in allAuthors {
            let trimmed = author.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !seen.contains(trimmed) else { continue }
            seen.insert(trimmed)
            unique.append(trimmed)
            if unique.count >= 10 { break }
        }
        return unique
    }
    
    // Kütüphanedeki kitaplardan benzersiz kategoriler (en fazla 10 tane)
    private var availableCategories: [String] {
        let allCategories = mergedBooks.compactMap { $0.categories }.flatMap { $0 }
        var seen = Set<String>()
        var unique: [String] = []
        for category in allCategories {
            let trimmed = category.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !seen.contains(trimmed) else { continue }
            seen.insert(trimmed)
            unique.append(trimmed)
            if unique.count >= 10 { break }
        }
        return unique
    }
    
    private var displayedBooks: [BookClass] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = trimmed.isEmpty ? mergedBooks : mergedBooks.filter { book in
            book.title.localizedCaseInsensitiveContains(trimmed) ||
            book.authors.contains(where: { $0.localizedCaseInsensitiveContains(trimmed) })
        }
        var filtered = filterByYear(base)
        filtered = filterByAuthor(filtered)
        filtered = filterByCategory(filtered)
        return sortByYear(filtered)
    }
    
    var body: some View {
        NavigationView {
            VStack {
                SearchBar(text: $searchText)
                    .padding(.horizontal)
                    .padding(.top, 8)
                
                BookFilterBar(
                    sortOption: $sortOption,
                    yearFilter: $yearFilter,
                    selectedAuthor: $selectedAuthor,
                    selectedCategory: $selectedCategory,
                    availableAuthors: availableAuthors,
                    availableCategories: availableCategories
                )
                .padding(.horizontal)
                .padding(.bottom, 6)
                
                if viewModel.isLoading {
                    ProgressView()
                        .tint(Theme.accentColor)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if let error = viewModel.errorMessage, !error.isEmpty {
                    ErrorStateView(
                        title: "Kütüphane yüklenemedi",
                        message: error,
                        action: retryLoad
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if displayedBooks.isEmpty {
                    emptyContent 
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(displayedBooks) { book in
                                NavigationLink(destination: detailView(for: book)) {
                                    BookCardView(book: book, isCurrentlyReading: currentlyReadingIds.contains(book.id))
                                }
                            }
                        }
                        .padding()
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .background(Theme.backgroundColor)
                }
            }
            .navigationTitle("Kütüphanem")
            .onAppear {
                viewModel.loadBooks()
                viewModel.loadWantToReadBooks()
                viewModel.loadCurrentlyReadingBooks()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.backgroundColor.ignoresSafeArea())
        }
        .tint(Theme.accentColor)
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
    
    private func detailView(for book: BookClass) -> some View {
        let isCurrentlyReadingBook = currentlyReadingIds.contains(book.id)
        return BookDetailView(
            book: book,
            onAddRead: { viewModel.toggleRead(book) },
            onAddWantToRead: { viewModel.toggleWantToRead(book) },
            onUpdateRating: { rating in
                viewModel.updateReadRating(for: book, rating: rating)
            },
            onUpdateReview: { review in
                viewModel.updateReadReview(for: book, review: review)
            },
            isRead: !isCurrentlyReadingBook,
            isWantToRead: viewModel.wantToReadBooks.contains(where: { $0.id == book.id }),
            isCurrentlyReading: isCurrentlyReadingBook
        )
    }
    
    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "books.vertical")
                .font(.system(size: 40))
                .foregroundColor(Theme.accentColor)
            Text("Kütüphanende kitap yok")
                .foregroundColor(Theme.textSecondary)
            Text("Keşfet sekmesinden kitap ekleyebilirsin.")
                .font(.caption)
                .foregroundColor(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    
    private var filteredEmptyState: some View {
        VStack(spacing: 8) {
            Text("Filtreye uygun kitap bulunamadı")
                .foregroundColor(Theme.textSecondary)
            Text("Arama veya filtreleri değiştirerek tekrar deneyin.")
                .font(.caption)
                .foregroundColor(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    
    @ViewBuilder
    private var emptyContent: some View {
        if mergedBooks.isEmpty {
            emptyState
        } else {
            filteredEmptyState
        }
    }

    private func retryLoad() {
        viewModel.loadBooks()
        viewModel.loadWantToReadBooks()
        viewModel.loadCurrentlyReadingBooks()
    }
    
    private func filterByYear(_ books: [BookClass]) -> [BookClass] {
        let currentYear = Calendar.current.component(.year, from: Date())
        switch yearFilter {
        case .all:
            return books
        case .last5:
            return books.filter { ($0.publishedYear ?? 0) >= currentYear - 4 }
        case .last10:
            return books.filter { ($0.publishedYear ?? 0) >= currentYear - 9 }
        case .last20:
            return books.filter { ($0.publishedYear ?? 0) >= currentYear - 19 }
        }
    }
    
    private func filterByAuthor(_ books: [BookClass]) -> [BookClass] {
        guard let author = selectedAuthor else { return books }
        return books.filter { $0.authors.contains(where: { $0.localizedCaseInsensitiveContains(author) }) }
    }
    
    private func filterByCategory(_ books: [BookClass]) -> [BookClass] {
        guard let category = selectedCategory else { return books }
        return books.filter { $0.categories?.contains(where: { $0.localizedCaseInsensitiveContains(category) }) ?? false }
    }
    
    private func sortByYear(_ books: [BookClass]) -> [BookClass] {
        switch sortOption {
        case .newest:
            return books.sorted(by: compareYearDescending)
        case .oldest:
            return books.sorted(by: compareYearAscending)
        case .titleAZ:
            return books.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .titleZA:
            return books.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedDescending }
        case .ratingHigh:
            return books.sorted { ($0.userRating ?? $0.averageRating.map { Int($0) } ?? 0) > ($1.userRating ?? $1.averageRating.map { Int($0) } ?? 0) }
        case .ratingLow:
            return books.sorted { ($0.userRating ?? $0.averageRating.map { Int($0) } ?? 0) < ($1.userRating ?? $1.averageRating.map { Int($0) } ?? 0) }
        }
    }
    
    private func compareYearDescending(_ lhs: BookClass, _ rhs: BookClass) -> Bool {
        switch (lhs.publishedYear, rhs.publishedYear) {
        case let (l?, r?):
            return l == r ? lhs.title < rhs.title : l > r
        case (nil, nil):
            return lhs.title < rhs.title
        case (nil, _):
            return false
        case (_, nil):
            return true
        }
    }
    
    private func compareYearAscending(_ lhs: BookClass, _ rhs: BookClass) -> Bool {
        switch (lhs.publishedYear, rhs.publishedYear) {
        case let (l?, r?):
            return l == r ? lhs.title < rhs.title : l < r
        case (nil, nil):
            return lhs.title < rhs.title
        case (nil, _):
            return false
        case (_, nil):
            return true
        }
    }
}

#Preview {
    LibraryView()
}
