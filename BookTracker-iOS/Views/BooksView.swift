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
                    let newState = viewModel.toggleRead(book)
                    showingAddBook = false
                    return newState
                },
                onAddWantToRead: { book in
                    let newState = viewModel.toggleWantToRead(book)
                    showingAddBook = false
                    return newState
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
                SearchBar(text: $query)
                    .padding(.horizontal)
                    .onChange(of: query) { newValue in
                        viewModel.searchBooks(query: newValue)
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
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.books) { book in
                                BookCardView(book: book)
                                    .onTapGesture { selectedBook = book }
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
                            }
                        }
                        .padding()
                    }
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
                        dismiss()
                        return isNowRead
                    },
                    onAddWantToRead: {
                        let isNowWant = onAddWantToRead(book)
                        if isNowWant {
                            wantToReadIds.insert(book.id)
                        } else {
                            wantToReadIds.remove(book.id)
                        }
                        dismiss()
                        return isNowWant
                    },
                    isRead: readIds.contains(book.id),
                    isWantToRead: wantToReadIds.contains(book.id)
                )
            }
        }
    }
}
