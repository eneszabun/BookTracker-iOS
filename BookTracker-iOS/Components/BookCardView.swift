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
                        .foregroundColor(Theme.buttonText)
                        .lineLimit(2)
                    
                    Text(book.authors.joined(separator: ", "))
                        .font(.caption)
                        .foregroundColor(Theme.buttonText.opacity(0.7))
                        .lineLimit(1)
                    
                    if let rating = book.averageRating {
                        HStack(spacing: 4) {
                            Image(systemName: "star.fill")
                                .foregroundColor(Theme.accentColor)
                            Text(String(format: "%.1f", rating))
                                .font(.caption)
                                .foregroundColor(Theme.buttonText)
                        }
                    }
                    
                    Spacer()
                }
                
                Spacer()
                
                // Bookmark Butonu
                Button(action: { isBookmarked.toggle() }) {
                    Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                        .foregroundColor(Theme.accentColor)
                }
            }
            
            // Açıklama
            if !book.description.isEmpty {
                Text(book.description)
                    .font(.caption)
                    .foregroundColor(Theme.buttonText.opacity(0.7))
                    .lineLimit(2)
            }
        }
        .padding()
        .background(Theme.cardBackground)
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Theme.buttonBorder, lineWidth: 1)
        )
        .shadow(color: Theme.buttonBorder.opacity(0.4), radius: 3, x: 0, y: 2)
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
