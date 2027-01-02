import SwiftUI

/// Liste ve arama sonuçlarındaki kitap satırı
struct BookRow: View {
    let book: BookClass
    var status: ReadingStatus?
    /// `userRating` arkadaşa aitse "Puanı"
    var ratingOwner = "Puanın"
    /// Durum etiketi olmadan ilerleme çizgisi gösterir
    var showsProgress = false

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            BookCover(book: book, width: 60)
            VStack(alignment: .leading, spacing: 4) {
                Text(book.title)
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(typeSize.isAccessibilitySize ? 4 : 2)
                Text(book.authorText)
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                details
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .multilineTextAlignment(.leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var details: some View {
        if status == .reading || showsProgress {
            VStack(alignment: .leading, spacing: 6) {
                if book.totalAmount ?? 0 > 0 { ProgressLine(progress: book.progressFraction) }
                Text(book.progressText)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
        } else {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(spacing: 12))
            layout {
                if let status { StatusLabel(status: status) }
                if let rating = book.displayRating, rating > 0 {
                    RatingLabel(rating: rating, owner: book.userRating != nil ? ratingOwner : nil)
                }
                if let year = book.publishedYear {
                    Text(String(year)).foregroundStyle(Theme.textSecondary)
                }
                if let pages = book.pageCount, pages > 0 {
                    Text("\(pages) sayfa").foregroundStyle(Theme.textSecondary)
                }
            }
            .font(.caption)
            .labelStyle(.titleAndIcon)
        }
    }
}

struct RatingLabel: View {
    let rating: Double
    /// Kişisel puanın sahibi; yoksa değer kaynağın ortalamasıdır
    var owner: String?
    var averageSuffix = " ort."

    var body: some View {
        let value = rating.formatted(.number.precision(.fractionLength(owner == nil ? 1 : 0)).locale(Constants.locale))
        HStack(spacing: 4) {
            Image(systemName: "star.fill").foregroundStyle(Theme.star)
            Text(owner.map { "\($0) \(value)" } ?? value + averageSuffix).foregroundStyle(Theme.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(owner ?? "Ortalama puan") \(value)")
    }
}

extension BookClass {
    var progressFraction: Double {
        guard let totalAmount, totalAmount > 0 else { return 0 }
        return min(Double(currentPage ?? 0) / Double(totalAmount), 1)
    }

    var progressText: String {
        let done = currentPage ?? 0
        guard let totalAmount, totalAmount > 0 else {
            return readingUnit == .pages ? "\(done) sayfa okundu" : "\(done) dakika dinlendi"
        }
        return "\(done) / \(totalAmount) \(readingUnit.name) · %\(Int(progressFraction * 100))"
    }
}

/// Yatay kaydırılan küçük kapak kartı
struct BookTile: View {
    let book: BookClass
    var width: CGFloat = 112

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            BookCover(book: book, width: width)
                .padding(.bottom, 4)
            Text(book.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
            Text(book.authorText)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
        }
        .multilineTextAlignment(.leading)
        .frame(width: width, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }
}

/// Başlıklı yatay kitap rafı
struct BookShelf: View {
    let title: String
    let books: [BookClass]
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: title, actionTitle: actionTitle, action: action)
                .padding(.horizontal, Constants.UI.spacing)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 16) {
                    ForEach(books) { book in
                        NavigationLink(value: book) { BookTile(book: book) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Constants.UI.spacing)
                .padding(.vertical, 6)
            }
        }
    }
}
