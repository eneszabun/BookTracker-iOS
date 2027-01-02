import SwiftUI

/// Yılın özetini paylaşılabilir görsele çevirir. Yalnızca sayılar ve en yüksek puanlı kitaplar yer alır.
struct YearRecapView: View {
    let stats: ReadingStats

    @Environment(\.dismiss) private var dismiss
    @State private var image: Image?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    RecapCard(stats: stats)
                        .clipShape(RoundedRectangle(cornerRadius: Constants.UI.cornerRadius, style: .continuous))
                    if let image {
                        ShareLink(item: image, preview: SharePreview("\(String(stats.year)) okuma özetim", image: image)) {
                            Text("Paylaş")
                        }
                        .buttonStyle(FilledButtonStyle())
                        .accessibilityIdentifier("share-recap")
                    }
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle("\(String(stats.year)) özeti")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Kapat") { dismiss() } }
            }
        }
        .onAppear {
            let renderer = ImageRenderer(content: RecapCard(stats: stats).frame(width: 340).environment(\.locale, Constants.locale))
            renderer.scale = 3
            image = renderer.uiImage.map(Image.init(uiImage:))
        }
    }
}

private struct RecapCard: View {
    let stats: ReadingStats

    private var favorites: [BookClass] {
        var seen = Set<String>()
        return stats.booksThisYear
            .filter { $0.userRating != nil && $0.isHidden != true && seen.insert($0.id).inserted }
            .sorted { ($0.userRating ?? 0) > ($1.userRating ?? 0) }
            .prefix(3).map { $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("\(String(stats.year)) yılında")
                .font(.headline)
                .foregroundStyle(Theme.onHeroSecondary)
            figure(stats.booksThisYear.count, "kitap bitirdim")
            figure(stats.pagesThisYear, "sayfa okudum")
            if stats.minutesThisYear > 0 { figure(stats.minutesThisYear, "dakika dinledim") }
            figure(stats.daysReadThisYear, "gün okudum")
            if !favorites.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("En sevdiklerim").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.onHeroSecondary)
                    ForEach(favorites) { Text($0.title).font(.body.weight(.semibold)).foregroundStyle(Theme.onHero).lineLimit(2) }
                }
            }
            Text("BookTracker").font(.caption.weight(.semibold)).foregroundStyle(Theme.onHeroSecondary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.brand)
        .dynamicTypeSize(.large)
    }

    private func figure(_ value: Int, _ label: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(value.formatted(.number.locale(Constants.locale)))
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.onHero)
            Text(label).font(.body).foregroundStyle(Theme.onHeroSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}
