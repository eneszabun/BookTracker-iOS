import SwiftUI

struct BooksView: View {
    @StateObject private var viewModel = BookViewModel()
    @State private var searchText = ""
    @State private var showingAddBook = false
    @State private var selectedBookForDetail: BookClass?
    
    var body: some View {
        NavigationView {
            VStack {
                SearchBar(text: $searchText)
                    .padding()
                
                if viewModel.isLoading {
                    ProgressView()
                        .tint(Theme.accentColor)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if let error = viewModel.errorMessage, !error.isEmpty {
                    Text(error)
                        .foregroundColor(Theme.accentColor)
                        .padding()
                } else if viewModel.books.isEmpty {
                    VStack {
                        Image(systemName: "books.vertical.fill")
                            .font(.system(size: 40))
                            .foregroundColor(Theme.accentColor)
                        Text("Henüz kitap eklenmedi")
                            .foregroundColor(Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.books) { book in
                                BookCardView(book: book)
                                    .onTapGesture { selectedBookForDetail = book }
                                    .contextMenu {
                                        Button {
                                            viewModel.addBook(book)
                                        } label: {
                                            Label("Okundu", systemImage: viewModel.books.contains(where: { $0.id == book.id }) ? "checkmark.circle.fill" : "checkmark.circle")
                                        }
                                        Button {
                                            viewModel.addWantToRead(book)
                                        } label: {
                                            Label("Okunacak", systemImage: viewModel.wantToReadBooks.contains(where: { $0.id == book.id }) ? "bookmark.fill" : "bookmark")
                                        }
                                    }
                            }
                        }
                        .padding()
                    }
                    .background(Theme.backgroundColor)
                }
            }
            .navigationTitle("Kitaplarım")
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
        .onChange(of: searchText, perform: { newValue in
            viewModel.searchBooks(query: newValue)
        })
        .tint(Theme.accentColor)
        .sheet(isPresented: $showingAddBook) {
            BookSearchSheet(
                readIds: Set(viewModel.books.map { $0.id }),
                wantToReadIds: Set(viewModel.wantToReadBooks.map { $0.id }),
                onAddRead: { book in
                    return viewModel.toggleRead(book)
                },
                onAddWantToRead: { book in
                    return viewModel.toggleWantToRead(book)
                }
            )
        }
        .sheet(item: $selectedBookForDetail) { book in
            BookDetailView(
                book: book,
                onAddRead: { return viewModel.toggleRead(book) },
                onAddWantToRead: { return viewModel.toggleWantToRead(book) },
                isRead: viewModel.books.contains(where: { $0.id == book.id }),
                isWantToRead: viewModel.wantToReadBooks.contains(where: { $0.id == book.id })
            )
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
    @State private var selectedBook: BookClass?
    @State private var selectedBookDetail: OpenLibraryWorkDetail?
    @State private var readIds: Set<String>
    @State private var wantToReadIds: Set<String>
    @State private var sortOption: SortOption = .relevance
    @State private var selectedLanguage: String?
    @State private var selectedYear: String?
    @State private var selectedAuthor: String?
    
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
                SearchBar(text: $query)
                    .padding(.horizontal)
                    .onChange(of: query) { newValue in
                        viewModel.searchBooks(query: newValue)
                    }
                
                if !viewModel.books.isEmpty {
                    filterControls
                        .padding(.horizontal)
                }
                
                if viewModel.isLoading {
                    ProgressView()
                        .tint(Theme.accentColor)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if let error = viewModel.errorMessage, !error.isEmpty {
                    Text(error)
                        .foregroundColor(Theme.accentColor)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if viewModel.books.isEmpty && !query.isEmpty {
                    Text("Sonuç bulunamadı")
                        .foregroundColor(Theme.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if !viewModel.books.isEmpty && filteredBooks.isEmpty {
                    Text("Filtrelere uyan sonuç bulunamadı")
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
            .sheet(item: $selectedBook) { book in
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
                    isRead: readIds.contains(book.id),
                    isWantToRead: wantToReadIds.contains(book.id),
                    openLibraryDetail: selectedBookDetail
                )
            }
            .onChange(of: selectedBook) { newValue in
                selectedBookDetail = nil
                guard let book = newValue else { return }
                viewModel.fetchOpenLibraryDetail(for: book) { detail in
                    selectedBookDetail = detail
                }
            }
        }
    }
    
    private var filteredBooks: [BookClass] {
        var results = viewModel.books
        
        if let language = selectedLanguage {
            results = results.filter { $0.language.lowercased() == language.lowercased() }
        }
        
        if let year = selectedYear {
            results = results.filter { $0.publishedYearText == year }
        }
        
        if let author = selectedAuthor {
            results = results.filter { book in
                book.authors.contains { $0.caseInsensitiveCompare(author) == .orderedSame }
            }
        }
        
        switch sortOption {
        case .relevance:
            break
        case .newest:
            results.sort {
                ($0.publishedYear ?? 0, $0.title) > ($1.publishedYear ?? 0, $1.title)
            }
        case .oldest:
            results.sort {
                ($0.publishedYear ?? Int.max, $0.title) < ($1.publishedYear ?? Int.max, $1.title)
            }
        case .authorAZ:
            results.sort {
                let lhs = $0.authors.first ?? $0.title
                let rhs = $1.authors.first ?? $1.title
                return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
            }
        }
        
        return results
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
            ForEach(filteredBooks) { book in
                BookCardView(book: book)
                    .contentShape(Rectangle())
                    .onTapGesture { selectedBook = book }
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
            }
        }
        .listStyle(.plain)
    }
    
    private var availableLanguages: [String] {
        Array(
            Set(
                viewModel.books
                    .map { $0.language.lowercased() }
            )
        )
        .filter { !$0.isEmpty }
        .sorted()
    }
    
    private var availableYears: [String] {
        Array(Set(viewModel.books.compactMap { $0.publishedYearText })).sorted(by: >)
    }
    
    private var availableAuthors: [String] {
        Array(
            Set(
                viewModel.books.flatMap { book in
                    book.authors.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                }
            )
        )
        .filter { !$0.isEmpty }
        .sorted()
    }
    
    private var filterControls: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                FilterMenuButton(
                    title: sortOption.title,
                    systemImage: "arrow.up.arrow.down",
                    isActive: sortOption != .relevance
                ) {
                    Button("Varsayılan") { sortOption = .relevance }
                    Button("Yeniden Eskiye") { sortOption = .newest }
                    Button("Eskiden Yeniye") { sortOption = .oldest }
                    Button("Yazar A-Z") { sortOption = .authorAZ }
                }
                
                if !availableLanguages.isEmpty {
                    FilterMenuButton(
                        title: selectedLanguage.map { "Dil: \(languageLabel(for: $0))" } ?? "Dil",
                        systemImage: "globe",
                        isActive: selectedLanguage != nil
                    ) {
                        Button("Tümü") { selectedLanguage = nil }
                        ForEach(availableLanguages, id: \.self) { lang in
                            Button(languageLabel(for: lang)) { selectedLanguage = lang }
                        }
                    }
                }
                
                if !availableYears.isEmpty {
                    FilterMenuButton(
                        title: selectedYear.map { "Yıl: \($0)" } ?? "Yıl",
                        systemImage: "calendar",
                        isActive: selectedYear != nil
                    ) {
                        Button("Tümü") { selectedYear = nil }
                        ForEach(availableYears, id: \.self) { year in
                            Button(year) { selectedYear = year }
                        }
                    }
                }
                
                if !availableAuthors.isEmpty {
                    FilterMenuButton(
                        title: selectedAuthor.map { "Yazar: \($0)" } ?? "Yazar",
                        systemImage: "person.text.rectangle",
                        isActive: selectedAuthor != nil
                    ) {
                        Button("Tümü") { selectedAuthor = nil }
                        ForEach(availableAuthors, id: \.self) { author in
                            Button(author) { selectedAuthor = author }
                        }
                    }
                }
            }
        }
    }
    
    private func languageLabel(for code: String) -> String {
        let normalized = code.lowercased()
        let locale = Locale.current
        let displayName = locale.localizedString(forLanguageCode: normalized) ?? normalized
        let formatted = displayName.capitalized(with: locale)
        return "\(formatted) (\(normalized))"
    }
    
    private enum SortOption: String {
        case relevance
        case newest
        case oldest
        case authorAZ
        
        var title: String {
            switch self {
            case .relevance:
                return "Sırala"
            case .newest:
                return "Yeni > Eski"
            case .oldest:
                return "Eski > Yeni"
            case .authorAZ:
                return "Yazar A-Z"
            }
        }
    }
    
    private struct FilterMenuButton<Content: View>: View {
        let title: String
        let systemImage: String
        var isActive: Bool = false
        @ViewBuilder var content: () -> Content
        
        var body: some View {
            Menu {
                content()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: systemImage)
                    Text(title)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(isActive ? Theme.cardBackground : Theme.buttonBackground)
                .foregroundColor(isActive ? Theme.accentColor : Theme.buttonText)
                .cornerRadius(10)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                    .stroke(isActive ? Theme.accentColor : Theme.buttonBorder, lineWidth: 1)
                )
            }
        }
    }
}
