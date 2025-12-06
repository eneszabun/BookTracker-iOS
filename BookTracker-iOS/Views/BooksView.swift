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
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if viewModel.books.isEmpty {
                    VStack {
                        Image(systemName: "books.vertical.fill")
                            .font(.system(size: 40))
                            .foregroundColor(.gray)
                        Text("Henüz kitap eklenmedi")
                            .foregroundColor(.gray)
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
        }
        .onChange(of: searchText, perform: { newValue in
            viewModel.searchBooks(query: newValue)
        })
    }
}

#Preview {
    BooksView()
}
