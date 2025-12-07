import SwiftUI

struct BooksView: View {
    @StateObject private var viewModel = BookViewModel()
    @State private var searchText = ""
    @State private var showingAddBook = false
    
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
        .onChange(of: searchText, perform: { newValue in
            viewModel.searchBooks(query: newValue)
        })
        .tint(Theme.accentColor)
        .sheet(isPresented: $showingAddBook) {
            BookSearchSheet { book in
                viewModel.addBook(book)
                showingAddBook = false
            }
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
    
    var onAdd: (BookClass) -> Void
    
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
                                    .onTapGesture {
                                        selectedBook = book
                                    }
                                    .contextMenu {
                                        Button("Kitabı Ekle") {
                                            onAdd(book)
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
                BookDetailView(book: book) {
                    onAdd(book)
                    dismiss()
                }
            }
        }
    }
}

private struct BookDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let book: BookClass
    var onAdd: (() -> Void)?
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let url = book.displayImageURL {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: .infinity)
                                    .cornerRadius(12)
                            case .failure(_):
                                placeholder
                            case .empty:
                                ProgressView()
                                    .tint(Theme.accentColor)
                                    .frame(maxWidth: .infinity)
                            @unknown default:
                                placeholder
                            }
                        }
                    } else {
                        placeholder
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text(book.title)
                            .font(Theme.title())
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
                        if !book.publishedDate.isEmpty {
                            Text("Yayın tarihi: \(book.publishedDate)")
                                .foregroundColor(Theme.textSecondary)
                                .font(Theme.caption())
                        }
                        if let pages = book.pageCount {
                            Text("Sayfa: \(pages)")
                                .foregroundColor(Theme.textSecondary)
                                .font(Theme.caption())
                        }
                    }
                    
                    if !book.description.isEmpty {
                        Text(book.description)
                            .font(Theme.body())
                            .foregroundColor(Theme.textPrimary)
                    }
                    
                    if let onAdd {
                        Button(action: onAdd) {
                            Text("Kitabı Ekle")
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Theme.buttonBackground)
                                .foregroundColor(Theme.buttonText)
                                .cornerRadius(8)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(Theme.buttonBorder, lineWidth: 1)
                                )
                        }
                    }
                }
                .padding()
            }
            .background(Theme.backgroundColor.ignoresSafeArea())
            .navigationTitle("Kitap Detayı")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private var placeholder: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Theme.buttonBackground)
            .frame(height: 220)
            .overlay(
                Image(systemName: "book.closed.fill")
                    .foregroundColor(Theme.textSecondary)
                    .font(.largeTitle)
            )
    }
}
