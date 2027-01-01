import SwiftUI

struct DiscoverView: View {
    @EnvironmentObject private var library: LibraryViewModel
    @StateObject private var search = SearchViewModel()
    @State private var text = ""
    @State private var filter = BookListFilter()

    private let topics = ["Türk edebiyatı", "Bilim kurgu", "Polisiye", "Tarih", "Psikoloji", "Şiir", "Felsefe", "Biyografi"]

    var body: some View {
        NavigationStack {
            ScrollView {
                content
                    .padding(.horizontal, Constants.UI.spacing)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.immediately)
            .screenBackground()
            .navigationTitle("Keşfet")
            .navigationDestination(for: BookClass.self) { BookDetailView(book: $0) }
            .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: "Kitap, yazar veya ISBN")
            .autocorrectionDisabled()
            .onSubmit(of: .search) { search.submit(text) }
            .onChange(of: text) { _, newValue in search.queryChanged(newValue) }
            .onChange(of: search.completedQuery) { filter = BookListFilter() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    BookFilterMenu(filter: $filter, books: search.books)
                        .disabled(search.books.isEmpty)
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if search.isLoading && search.books.isEmpty {
            ProgressView().controlSize(.large).frame(maxWidth: .infinity, minHeight: 280)
        } else if let message = search.errorMessage {
            MessageState(title: "Arama yapılamadı", message: message, systemImage: "wifi.exclamationmark", actionTitle: "Tekrar dene", action: search.retry)
        } else if search.completedQuery.isEmpty {
            suggestions
        } else if search.books.isEmpty {
            MessageState(title: "Sonuç bulunamadı", message: "“\(search.completedQuery)” için kitap yok. Yazımı kontrol et ya da yazar adıyla dene.", systemImage: "magnifyingglass")
        } else {
            results
        }
    }

    @ViewBuilder
    private var results: some View {
        let visible = filter.apply(to: search.books)
        LazyVStack(spacing: 10) {
            if visible.isEmpty {
                MessageState(title: "Filtreyle eşleşen kitap yok", message: "Filtreleri temizleyip tüm sonuçlara dönebilirsin.", systemImage: "line.3.horizontal.decrease", actionTitle: "Filtreleri temizle") {
                    filter.clearFilters()
                }
            }
            ForEach(visible) { book in
                let shown = library.savedEdition(of: book) ?? book
                SearchResultRow(book: shown, status: library.status(of: shown.id)) {
                    library.addToWantToRead(shown)
                }
            }
            if !search.otherLanguageBooks.isEmpty {
                Button("Diğer dillerdeki sonuçları göster (\(search.otherLanguageBooks.count))", action: search.showOtherLanguages)
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityIdentifier("show-other-languages")
            }
            if search.loadMoreFailed {
                VStack(spacing: 4) {
                    Text("Diğer sonuçlar yüklenemedi.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                    Button("Tekrar dene", action: search.loadMoreIfNeeded)
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                }
                .frame(maxWidth: .infinity)
            } else if search.hasMoreResults {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .onAppear(perform: search.loadMoreIfNeeded)
                    // Sayfa değişince görünüm yenilensin ki onAppear yeniden tetiklensin
                    .id(search.currentOffset)
            }
        }
        .opacity(search.isLoading ? 0.5 : 1)
    }

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 28) {
            if !search.recentSearches.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    SectionHeader(title: "Son aramalar", actionTitle: "Temizle", action: search.clearRecentSearches)
                    ForEach(search.recentSearches, id: \.self) { query in
                        Button {
                            run(query)
                        } label: {
                            Label(query, systemImage: "clock.arrow.circlepath")
                                .foregroundStyle(Theme.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Konulara göz at")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                    ForEach(Array(topics.enumerated()), id: \.element) { index, topic in
                        TopicTile(title: topic, paletteIndex: index) { run(topic) }
                    }
                }
            }
        }
    }

    private func run(_ query: String) {
        text = query
        search.submit(query)
    }
}

private struct TopicTile: View {
    let title: String
    let paletteIndex: Int
    let action: () -> Void

    var body: some View {
        let palette = Theme.covers[paletteIndex % Theme.covers.count]
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
                .background(alignment: .bottomTrailing) {
                    Circle()
                        .fill(palette.accent.opacity(0.3))
                        .frame(width: 84, height: 84)
                        .offset(x: 22, y: 30)
                }
                .background(palette.base)
                .clipShape(RoundedRectangle(cornerRadius: Constants.UI.controlRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct SearchResultRow: View {
    let book: BookClass
    let status: ReadingStatus?
    let onAdd: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            NavigationLink(value: book) { BookRow(book: book, status: status == .reading ? nil : status) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("result-\(book.id)")
            if let status {
                Image(systemName: status.systemImage)
                    .font(.title3)
                    .foregroundStyle(status.color)
                    .frame(width: 44, height: 44)
                    .accessibilityLabel(status.title)
            } else {
                Button(action: onAdd) {
                    Image(systemName: "bookmark")
                        .font(.title3)
                        .foregroundStyle(Theme.primary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Okunacaklara ekle")
                .accessibilityIdentifier("add-\(book.id)")
            }
        }
        .cardStyle(padding: 12)
        .sensoryFeedback(.success, trigger: status) { old, new in old == nil && new != nil }
    }
}
