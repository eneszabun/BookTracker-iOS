import SwiftUI

struct BookCardView: View {
    let book: BookClass
    var isCurrentlyReading: Bool = false
    @State private var isBookmarked = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                cover

                VStack(alignment: .leading, spacing: 6) {
                    if isCurrentlyReading {
                        Text("OKUNUYOR")
                            .font(Theme.caption2(.bold))
                            .foregroundColor(Theme.onAccent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Theme.accentStrong)
                            .clipShape(Capsule())
                    }

                    Text(book.title)
                        .font(.headline)
                        .foregroundColor(Theme.buttonText)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    
                    Text(authorText)
                        .font(.caption)
                        .foregroundColor(Theme.buttonText.opacity(0.75))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    
                    if let rating = book.averageRating {
                        HStack(spacing: 4) {
                            Image(systemName: "star.fill")
                                .foregroundColor(Theme.accentColor)
                            Text(String(format: "%.1f", rating))
                                .font(.caption)
                                .foregroundColor(Theme.buttonText)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Ortalama puan")
                        .accessibilityValue(String(format: "5 üzerinden %.1f", rating))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            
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
    
    private var cover: some View {
        Group {
            if let imageURL = book.displayImageURL {
                AsyncImage(url: imageURL) { image in
                    image
                        .resizable()
                        .scaledToFill()
                } placeholder: {
                    placeholder
                }
            } else {
                placeholder
            }
        }
        .frame(width: 60, height: 90)
        .clipped()
        .cornerRadius(4)
    }
    
    private var placeholder: some View {
        BookCoverPlaceholder(cornerRadius: 4, fill: Theme.buttonBackground, iconColor: Theme.buttonText.opacity(0.3))
    }
    
    private var authorText: String {
        let authors = book.authors.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        if let first = authors.first {
            return authors.count > 1 ? "\(first) +\(authors.count - 1)" : first
        }
        return "Bilinmeyen Yazar"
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
        publisher: "Yayınevi",
        categories: ["Kurgu"],
        pageCount: 320,
        isbn: "1234567890",
        industryIdentifiers: nil,
        userRating: nil,
        userReview: nil,
        ratingsAverage: nil,
        firstPublishYear: nil,
        editionCount: nil,
        authorKey: nil
    ))
}
