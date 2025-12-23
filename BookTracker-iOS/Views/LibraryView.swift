import SwiftUI

struct LibraryView: View {
    @StateObject private var viewModel = BookViewModel()
    @State private var searchText: String = ""
    
    private var filteredBooks: [BookClass] {
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return viewModel.libraryBooks
        }
        return viewModel.libraryBooks.filter { book in
            book.title.localizedCaseInsensitiveContains(searchText) ||
            book.authors.contains(where: { $0.localizedCaseInsensitiveContains(searchText) })
        }
    }
    
    var body: some View {
        NavigationView {
            VStack {
                SearchBar(text: $searchText)
                    .padding(.horizontal)
                    .padding(.top, 8)
                
                if viewModel.isLoading {
                    ProgressView()
                        .tint(Theme.accentColor)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if filteredBooks.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredBooks) { book in
                                NavigationLink(destination: detailView(for: book)) {
                                    BookCardView(book: book)
                                }
                            }
                        }
                        .padding()
                    }
                    .background(Theme.backgroundColor)
                }
            }
            .navigationTitle("Kütüphanem")
            .onAppear {
                viewModel.loadBooks()
                viewModel.loadWantToReadBooks()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.backgroundColor.ignoresSafeArea())
        }
        .tint(Theme.accentColor)
    }
    
    private func detailView(for book: BookClass) -> some View {
        BookDetailView(
            book: book,
            onAddRead: { viewModel.toggleRead(book) },
            onAddWantToRead: { viewModel.toggleWantToRead(book) },
            isRead: true,
            isWantToRead: viewModel.wantToReadBooks.contains(where: { $0.id == book.id })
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
}

#Preview {
    LibraryView()
}
