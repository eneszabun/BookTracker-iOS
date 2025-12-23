import SwiftUI

struct BooksView: View {
    @StateObject private var viewModel = BookViewModel()
    @State private var searchText = ""
    @State private var showingAddBook = false
    
    var body: some View {
        NavigationView {
            VStack {
                SearchBar(text: $searchText) {
                    viewModel.searchBooks(query: searchText)
                }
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
                        Image("AppLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 120, height: 120)
                            .opacity(0.15)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.books) { book in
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
                            }
                        }
                        .padding()
                    }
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
    }
    
    private func detailView(for book: BookClass) -> some View {
        BookDetailView(
            book: book,
            onAddRead: { return viewModel.toggleRead(book) },
            onAddWantToRead: { return viewModel.toggleWantToRead(book) },
            isRead: viewModel.libraryBooks.contains(where: { $0.id == book.id }),
            isWantToRead: viewModel.wantToReadBooks.contains(where: { $0.id == book.id })
        )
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
                    viewModel.searchBooks(query: query, allowLocalFallbackOnEmpty: false)
                }
                .padding(.horizontal)
                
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
            }
        }
        .listStyle(.plain)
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
            isRead: readIds.contains(book.id),
            isWantToRead: wantToReadIds.contains(book.id)
        )
    }
}
