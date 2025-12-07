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
                                BookCardView(book: book)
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
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.backgroundColor.ignoresSafeArea())
        }
        .tint(Theme.accentColor)
    }
}

#Preview {
    WantToReadView()
}
