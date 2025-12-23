import SwiftUI

struct WantToReadView: View {
    @StateObject private var viewModel = BookViewModel()
    @State private var searchText = ""
    
    var body: some View {
        NavigationView {
            VStack {
                SearchBar(text: $searchText)
                    .padding()
                
                if viewModel.wantToReadBooks.isEmpty {
                    VStack {
                        Image(systemName: "bookmark")
                            .font(.system(size: 40))
                            .foregroundColor(Theme.accentColor)
                        Text("Okunmak istenen kitap yok")
                            .foregroundColor(Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.wantToReadBooks) { book in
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
            .navigationTitle("Okunacaklar")
            .onAppear {
                viewModel.loadWantToReadBooks()
                viewModel.loadBooks()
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
            isRead: viewModel.libraryBooks.contains(where: { $0.id == book.id }),
            isWantToRead: true
        )
    }
}

#Preview {
    WantToReadView()
}
