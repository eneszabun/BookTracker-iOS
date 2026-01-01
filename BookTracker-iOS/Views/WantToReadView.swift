import SwiftUI

struct WantToReadView: View {
    @StateObject private var viewModel = BookViewModel()
    @State private var searchText = ""
    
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
                    ErrorStateView(
                        title: "Okunacaklar yüklenemedi",
                        message: error,
                        action: retryLoad
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if viewModel.wantToReadBooks.isEmpty {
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
                    .scrollDismissesKeyboard(.interactively)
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
            onAddRead: { viewModel.toggleRead(book) },
            onAddWantToRead: { viewModel.toggleWantToRead(book) },
            onUpdateRating: { rating in
                viewModel.updateReadRating(for: book, rating: rating)
            },
            onUpdateReview: { review in
                viewModel.updateReadReview(for: book, review: review)
            },
            isRead: viewModel.libraryBooks.contains(where: { $0.id == book.id }),
            isWantToRead: true
        )
    }
    
    private func retryLoad() {
        viewModel.loadWantToReadBooks()
        viewModel.loadBooks()
    }
}

#Preview {
    WantToReadView()
}
