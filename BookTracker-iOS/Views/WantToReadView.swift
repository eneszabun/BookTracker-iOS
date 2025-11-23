import SwiftUI

struct WantToReadView: View {
    @StateObject private var viewModel = BookViewModel()
    @State private var searchText = ""
    
    var body: some View {
        NavigationStack {
            VStack {
                SearchBar(text: $searchText)
                    .padding()
                
                if viewModel.wantToReadBooks.isEmpty {
                    VStack {
                        Image(systemName: "bookmark")
                            .font(.system(size: 40))
                            .foregroundColor(.gray)
                        Text("Okunmak istenen kitap yok")
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.wantToReadBooks) { book in
                                BookCardView(book: book)
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("Okunacaklar")
            .onAppear {
                viewModel.loadWantToReadBooks()
            }
        }
    }
}

#Preview {
    WantToReadView()
}
