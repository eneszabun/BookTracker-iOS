import SwiftUI

/// Kitap kapağı. Görsel yoksa ya da yüklenemezse başlıktan üretilen bir kapak gösterir;
/// yüklenirken göstermez, yoksa kapak bulunamamış sanılır.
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
                    LoadedCover(url: url, thumbnailURL: book.displayImageURL).id(url)
                }
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: width * 0.06, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: width * 0.05, y: width * 0.04)
            .accessibilityHidden(true)
    }
}

private struct LoadedCover: View {
    let url: URL
    /// Büyük kapak inene kadar, listede zaten inmiş olan küçüğü gösterilir
    let thumbnailURL: URL?

    @State private var image: UIImage?
    @State private var hasFailed = false

    var body: some View {
        let loader = CoverImageLoader.shared
        ZStack {
            if let shown = image ?? loader.cachedImage(for: url) ?? thumbnailURL.flatMap(loader.cachedImage) {
                Image(uiImage: shown).resizable().scaledToFill().transition(.opacity)
            } else if !hasFailed {
                Theme.fill
                ProgressView().controlSize(.small)
            }
        }
        .onAppear {
            guard image == nil else { return }
            hasFailed = false
            loader.load(url) { loaded in
                withAnimation(.easeOut(duration: 0.25)) {
                    image = loaded
                    hasFailed = loaded == nil
                }
            }
        }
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
                .fill(palette.accent.opacity(0.2))
                .frame(width: width, height: width)
                .offset(x: width * 0.5, y: width * 0.3)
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
                // Liste boyutundaki kapaklarda yazar adı okunmayacak kadar küçülür
                if width >= 90 {
                    Text(author)
                        .font(.system(size: width * 0.085, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                }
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
