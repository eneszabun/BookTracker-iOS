import SwiftUI

struct BookCardView: View {
    let book: BookClass
    @State private var isBookmarked = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                // Kitap Resmi
                if let imageURL = book.displayImageURL {
                    AsyncImage(url: imageURL) { image in
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(width: 60, height: 90)
                            .cornerRadius(4)
                    } placeholder: {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.gray.opacity(0.3))
                            .frame(width: 60, height: 90)
                    }
                } else {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 60, height: 90)
                }
                
                // Kitap Bilgileri
                VStack(alignment: .leading, spacing: 8) {
                    Text(book.title)
                        .font(.headline)
                        .lineLimit(2)
                    
                    Text(book.authors.joined(separator: ", "))
                        .font(.caption)
                        .foregroundColor(.gray)
                        .lineLimit(1)
                    
                    if let rating = book.averageRating {
                        HStack(spacing: 4) {
                            Image(systemName: "star.fill")
                                .foregroundColor(.yellow)
                            Text(String(format: "%.1f", rating))
                                .font(.caption)
                        }
                    }
                    
                    Spacer()
                }
                
                Spacer()
                
                // Bookmark Butonu
                Button(action: { isBookmarked.toggle() }) {
                    Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                        .foregroundColor(.accentColor)
                }
            }
            
            // Açıklama
            if let description = book.description, !description.isEmpty {
                Text(description)
                    .font(.caption)
                    .foregroundColor(.gray)
                    .lineLimit(2)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(8)
        .shadow(radius: 2)
    }
}

#Preview {
    BookCardView(book: BookClass(
        id: "1",
        title: "İnsan Olmak",
        authors: ["Barış Müstecaplıoğlu"],
        description: "Kitap açıklaması",
        imageLinks: nil,
        averageRating: 4.5,
        language: "tr",
        publishedDate: "2020",
        pageCount: 320,
        isbn: "1234567890",
        industryIdentifiers: nil
    ))
}
