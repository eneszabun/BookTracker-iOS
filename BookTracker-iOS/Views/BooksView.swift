import SwiftUI

struct BooksView: View {
    @StateObject private var viewModel = BookViewModel()
    @State private var searchText = ""
    @State private var showingAddBook = false
    @State private var sortOption: BookSortOption = .newest
    @State private var yearFilter: BookYearFilter = .all
    @State private var selectedAuthor: String?
    @State private var selectedCategory: String?
    
    // Arama aktif mi kontrolü
    private var isSearchActive: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !viewModel.books.isEmpty
    }
    
    // Mevcut sonuçlardan benzersiz yazarlar (en fazla 10 tane)
    private var availableAuthors: [String] {
        let allAuthors = viewModel.books.flatMap { $0.authors }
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
    
    // Mevcut sonuçlardan benzersiz kategoriler (en fazla 10 tane)
    private var availableCategories: [String] {
        let allCategories = viewModel.books.compactMap { $0.categories }.flatMap { $0 }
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
    
    var body: some View {
        NavigationView {
            VStack {
                SearchBar(text: $searchText) {
                    // Yeni arama yapıldığında filtreleri sıfırla
                    selectedAuthor = nil
                    selectedCategory = nil
                    viewModel.searchBooks(query: searchText)
                }
                .padding()
                
                // Filtreler sadece aktif arama sonuçları varken görünsün
                if isSearchActive {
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
                }
                
                if viewModel.isLoading {
                    ProgressView()
                        .tint(Theme.accentColor)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if let error = viewModel.errorMessage, !error.isEmpty {
                    ErrorStateView(
                        title: errorTitle,
                        message: error,
                        action: retryLoad
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if viewModel.books.isEmpty {
                    emptyState
                } else if displayedBooks.isEmpty {
                    filteredEmptyState
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(displayedBooks) { book in
                                NavigationLink(destination: detailView(for: book)) {
                                    BookCardView(book: book)
                                }
                                .contextMenu {
                                    Button {
                                        viewModel.addBook(book)
                                    } label: {
                                        Label("Okundu", systemImage: viewModel.libraryBooks.contains(where: { $0.id == book.id }) ? "checkmark.circle.fill" : "checkmark.circle")
                                    }
                                    Button {
                                        viewModel.addWantToRead(book)
                                    } label: {
                                        Label("Okunacak", systemImage: viewModel.wantToReadBooks.contains(where: { $0.id == book.id }) ? "bookmark.fill" : "bookmark")
                                    }
                                }
                                .onAppear {
                                    // Sonsuz scroll: son 5 kitaba yaklaştığında daha fazla yükle
                                    if book.id == displayedBooks.suffix(5).first?.id {
                                        viewModel.loadMoreResults()
                                    }
                                }
                            }
                            
                            // Daha fazla yükleniyor göstergesi
                            if viewModel.isLoadingMore {
                                HStack {
                                    Spacer()
                                    ProgressView()
                                        .tint(Theme.accentColor)
                                        .padding()
                                    Spacer()
                                }
                            }
                        }
                        .padding()
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .background(Theme.backgroundColor)
                }
            }
            .navigationTitle("Keşfet")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { showingAddBook = true }) {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.backgroundColor.ignoresSafeArea())
        }
        .onAppear {
            viewModel.loadBooks()
            viewModel.loadWantToReadBooks()
        }
        .tint(Theme.accentColor)
        .sheet(isPresented: $showingAddBook) {
            BookSearchSheet(
                readIds: Set(viewModel.libraryBooks.map { $0.id }),
                wantToReadIds: Set(viewModel.wantToReadBooks.map { $0.id }),
                onAddRead: { book in
                    return viewModel.toggleRead(book)
                },
                onAddWantToRead: { book in
                    return viewModel.toggleWantToRead(book)
                }
            )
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
    
    private func detailView(for book: BookClass) -> some View {
        BookDetailView(
            book: book,
            onAddRead: { return viewModel.toggleRead(book) },
            onAddWantToRead: { return viewModel.toggleWantToRead(book) },
            onUpdateRating: { rating in
                viewModel.updateReadRating(for: book, rating: rating)
            },
            onUpdateReview: { review in
                viewModel.updateReadReview(for: book, review: review)
            },
            isRead: viewModel.libraryBooks.contains(where: { $0.id == book.id }),
            isWantToRead: viewModel.wantToReadBooks.contains(where: { $0.id == book.id })
        )
    }
    
    private func retryLoad() {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            viewModel.loadBooks()
            viewModel.loadWantToReadBooks()
        } else {
            viewModel.searchBooks(query: searchText)
        }
    }
    
    private var emptyState: some View {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return VStack(spacing: 12) {
            Image("AppLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 120, height: 120)
                .opacity(0.15)
            
            Text(trimmed.isEmpty ? "Keşfetmek için kitap ara" : "Sonuç bulunamadı")
                .foregroundColor(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    
    private var filteredEmptyState: some View {
        VStack(spacing: 8) {
            Text("Filtreye uygun sonuç bulunamadı")
                .foregroundColor(Theme.textSecondary)
            Text("Filtreleri değiştirerek tekrar deneyin.")
                .font(.caption)
                .foregroundColor(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    
    private var errorTitle: String {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Veriler yüklenemedi" : "Arama yapılamadı"
    }
    
    private var displayedBooks: [BookClass] {
        applyFilters(to: viewModel.books)
    }
    
    private func applyFilters(to books: [BookClass]) -> [BookClass] {
        var filtered = filterByYear(books)
        filtered = filterByAuthor(filtered)
        filtered = filterByCategory(filtered)
        return sortByYear(filtered)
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
    BooksView()
}

private struct BookSearchSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = BookViewModel()
    @State private var query: String = ""
    @State private var readIds: Set<String>
    @State private var wantToReadIds: Set<String>
    
    var onAddRead: (BookClass) -> Bool
    var onAddWantToRead: (BookClass) -> Bool
    
    init(readIds: Set<String>, wantToReadIds: Set<String>, onAddRead: @escaping (BookClass) -> Bool, onAddWantToRead: @escaping (BookClass) -> Bool) {
        _readIds = State(initialValue: readIds)
        _wantToReadIds = State(initialValue: wantToReadIds)
        self.onAddRead = onAddRead
        self.onAddWantToRead = onAddWantToRead
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 12) {
                SearchBar(text: $query) {
                    viewModel.searchBooks(query: query)
                }
                .padding(.horizontal)
                
                if viewModel.isLoading {
                    ProgressView()
                        .tint(Theme.accentColor)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if let error = viewModel.errorMessage, !error.isEmpty {
                    ErrorStateView(
                        title: "Arama yapılamadı",
                        message: error,
                        action: retrySearch
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if viewModel.books.isEmpty && !query.isEmpty {
                    Text("Sonuç bulunamadı")
                        .foregroundColor(Theme.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else {
                    resultsList
                }
            }
            .navigationTitle("Kitap Ara")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
            .background(Theme.backgroundColor.ignoresSafeArea())
        }
    }
    
    private func retrySearch() {
        viewModel.searchBooks(query: query)
    }
    
    @ViewBuilder
    private var resultsList: some View {
        if #available(iOS 16.0, *) {
            baseResultsList
                .scrollContentBackground(.hidden)
        } else {
            baseResultsList
        }
    }
    
    private var baseResultsList: some View {
        List {
            ForEach(viewModel.books) { book in
                NavigationLink(destination: detailView(for: book)) {
                    BookCardView(book: book)
                }
                .contentShape(Rectangle())
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        let isInWant = wantToReadIds.contains(book.id)
                        Button {
                            let isNowWant = onAddWantToRead(book)
                            if isNowWant {
                                wantToReadIds.insert(book.id)
                            } else {
                                wantToReadIds.remove(book.id)
                            }
                        } label: {
                            Label(isInWant ? "Listeden çıkar" : "Okunacak", systemImage: isInWant ? "bookmark.slash" : "bookmark.fill")
                        }
                        .tint(Theme.accentColor)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        let isInRead = readIds.contains(book.id)
                        Button {
                            let isNowRead = onAddRead(book)
                            if isNowRead {
                                readIds.insert(book.id)
                            } else {
                                readIds.remove(book.id)
                            }
                        } label: {
                            Label(isInRead ? "Okundu kaldır" : "Okundu", systemImage: isInRead ? "xmark.circle.fill" : "checkmark.circle.fill")
                        }
                        .tint(isInRead ? .red : .green)
                    }
                    .contextMenu {
                        Button("Okundu olarak ekle") {
                            let isNowRead = onAddRead(book)
                            if isNowRead {
                                readIds.insert(book.id)
                            } else {
                                readIds.remove(book.id)
                            }
                            dismiss()
                        }
                        Button("Okunacaklara ekle") {
                            let isNowWant = onAddWantToRead(book)
                            if isNowWant {
                                wantToReadIds.insert(book.id)
                            } else {
                                wantToReadIds.remove(book.id)
                            }
                            dismiss()
                        }
                    }
                    .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .onAppear {
                    // Sonsuz scroll: son 5 kitaba yaklaştığında daha fazla yükle
                    if book.id == viewModel.books.suffix(5).first?.id {
                        viewModel.loadMoreResults()
                    }
                }
            }
            
            // Daha fazla yükleniyor göstergesi
            if viewModel.isLoadingMore {
                HStack {
                    Spacer()
                    ProgressView()
                        .tint(Theme.accentColor)
                        .padding()
                    Spacer()
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.interactively)
    }
    
    private func detailView(for book: BookClass) -> some View {
        BookDetailView(
            book: book,
            onAddRead: {
                let isNowRead = onAddRead(book)
                if isNowRead {
                    readIds.insert(book.id)
                } else {
                    readIds.remove(book.id)
                }
                return isNowRead
            },
            onAddWantToRead: {
                let isNowWant = onAddWantToRead(book)
                if isNowWant {
                    wantToReadIds.insert(book.id)
                } else {
                    wantToReadIds.remove(book.id)
                }
                return isNowWant
            },
            onUpdateRating: { rating in
                viewModel.updateReadRating(for: book, rating: rating)
                readIds.insert(book.id)
            },
            onUpdateReview: { review in
                viewModel.updateReadReview(for: book, review: review)
                readIds.insert(book.id)
            },
            isRead: readIds.contains(book.id),
            isWantToRead: wantToReadIds.contains(book.id)
        )
    }
}
