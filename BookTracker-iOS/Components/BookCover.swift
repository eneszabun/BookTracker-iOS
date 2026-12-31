import SwiftUI

/// Kitap kapağı. Görsel yoksa ya da yüklenemezse başlıktan üretilen bir kapak gösterir.
struct BookCover: View {
    let book: BookClass
    var url: URL?
    let width: CGFloat

    init(book: BookClass, url: URL? = nil, width: CGFloat) {
        self.book = book
        self.url = url ?? book.displayImageURL
        self.width = width
    }

    private var height: CGFloat { width * Constants.UI.coverRatio }

    var body: some View {
        GeneratedCover(title: book.title, author: book.authors.first ?? "", paletteIndex: book.paletteIndex(count: Theme.covers.count), width: width)
            .overlay {
                if let url {
                    AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.25))) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        }
                    }
                }
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: width * 0.06, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: width * 0.05, y: width * 0.04)
            .accessibilityHidden(true)
    }
}

/// Punto kapak genişliğine bağlıdır: metin kapağın parçasıdır, Dynamic Type ile büyümez
struct GeneratedCover: View {
    let title: String
    let author: String
    let paletteIndex: Int
    let width: CGFloat

    var body: some View {
        let palette = Theme.covers[paletteIndex % Theme.covers.count]
        ZStack(alignment: .topLeading) {
            palette.base
            Circle()
                .fill(palette.accent.opacity(0.22))
                .frame(width: width * 1.1, height: width * 1.1)
                .offset(x: width * 0.42, y: width * 0.72)
            Circle()
                .stroke(palette.accent.opacity(0.45), lineWidth: max(1, width * 0.012))
                .frame(width: width * 0.7, height: width * 0.7)
                .offset(x: width * 0.12, y: width * 0.98)
            Rectangle()
                .fill(.black.opacity(0.18))
                .frame(width: width * 0.05)

            VStack(alignment: .leading, spacing: width * 0.05) {
                Text(title)
                    .font(.system(size: width * 0.125, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(5)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Text(author)
                    .font(.system(size: width * 0.085, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(2)
            }
            .padding(.leading, width * 0.13)
            .padding(.trailing, width * 0.08)
            .padding(.vertical, width * 0.12)
        }
        .frame(width: width, height: width * Constants.UI.coverRatio)
        .clipped()
        .dynamicTypeSize(.large)
    }
}

#Preview {
    HStack {
        ForEach(0..<3) { index in
            GeneratedCover(title: "Saatleri Ayarlama Enstitüsü", author: "Ahmet Hamdi Tanpınar", paletteIndex: index, width: 110)
        }
    }
    .padding()
}
