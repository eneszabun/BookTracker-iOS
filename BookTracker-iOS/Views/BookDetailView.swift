import SwiftUI

struct BookDetailView: View {
    let book: BookClass
    /// Arkadaşın kütüphanesinden açıldıysa onun durumu
    let friend: FriendBook?

    @EnvironmentObject private var library: LibraryViewModel
    @StateObject private var detail: BookDetailViewModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var isAddingEntry = false
    @State private var isFinishing = false
    @State private var isReviewing = false
    @State private var isEditingPageCount = false
    @State private var pageCountText = ""
    @State private var listToRemoveFrom: BookList?
    @State private var isDescriptionExpanded = false
    @State private var isPickingCover = false
    /// Henüz listelerde olmayan kitap için seçilen kapak; kitap eklenince onunla kaydedilir
    @State private var chosenCover: ImageLinks?

    init(book: BookClass, friend: FriendBook? = nil) {
        self.book = book
        self.friend = friend
        _detail = StateObject(wrappedValue: BookDetailViewModel(book: book))
    }

    private var stored: BookClass {
        var version = library.storedVersion(of: book)
        if status == nil, let chosenCover { version.imageLinks = chosenCover }
        return version
    }
    private var status: ReadingStatus? { library.status(of: book.id) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                if let friend {
                    friendCard(friend).padding(.horizontal, Constants.UI.spacing)
                }
                actions
                    .padding(.horizontal, Constants.UI.spacing)
                if status == .reading {
                    ReadingLogSection(book: stored, onEditPageCount: beginEditingPageCount) { entry in
                        library.removeReadingEntry(entry.id, from: stored)
                    }
                    .padding(.horizontal, Constants.UI.spacing)
                }
                if status == .read {
                    evaluation.padding(.horizontal, Constants.UI.spacing)
                    if let entries = stored.readingEntries, !entries.isEmpty {
                        ReadingLogSection(book: stored)
                            .padding(.horizontal, Constants.UI.spacing)
                    }
                }
                if !detail.description.isEmpty {
                    descriptionSection.padding(.horizontal, Constants.UI.spacing)
                }
                facts.padding(.horizontal, Constants.UI.spacing)
                if !detail.authorBooks.isEmpty {
                    BookShelf(title: "Yazarın diğer kitapları", books: detail.authorBooks)
                }
                if !detail.similarBooks.isEmpty {
                    BookShelf(title: "Benzer kitaplar", books: detail.similarBooks)
                }
            }
            .padding(.bottom, 32)
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { moreMenu }
        }
        .onAppear { detail.load() }
        .sheet(isPresented: $isAddingEntry) { ReadingEntrySheet(book: stored) }
        .sheet(isPresented: $isFinishing) { FinishBookSheet(book: stored) }
        .sheet(isPresented: $isReviewing) { ReviewSheet(book: stored, draft: library.unsavedReviews[book.id]) }
        .sheet(isPresented: $isPickingCover) {
            CoverPickerSheet(detail: detail, current: stored.displayImageURL, onSelect: setCover)
        }
        .onChange(of: detail.suggestedCover?.thumbnail) {
            if stored.displayImageURL == nil, let cover = detail.suggestedCover { setCover(cover) }
        }
        .alert("Kaç sayfa?", isPresented: $isEditingPageCount) {
            TextField("Sayfa sayısı", text: $pageCountText).keyboardType(.numberPad)
            Button("Kaydet") {
                library.updatePageCount(for: stored, pageCount: Int(pageCountText) ?? 0)
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Elindeki baskının sayfa sayısını gir; ilerlemen buna göre hesaplanır.")
        }
        .confirmationDialog(
            "Listeden kaldırılsın mı?",
            isPresented: Binding(get: { listToRemoveFrom != nil }, set: { if !$0 { listToRemoveFrom = nil } }),
            titleVisibility: .visible,
            presenting: listToRemoveFrom
        ) { list in
            Button("Kaldır", role: .destructive) { library.remove(stored, from: list) }
            Button("Vazgeç", role: .cancel) {}
        } message: { list in
            Text(list.removalWarning)
        }
    }

    private func setCover(_ links: ImageLinks) {
        if status == nil {
            chosenCover = links
        } else {
            library.updateCover(for: stored, imageLinks: links)
        }
    }

    // MARK: - Üst bölüm

    private var header: some View {
        VStack(spacing: 18) {
            BookCover(book: stored, url: stored.largeImageURL ?? detail.coverURL, width: 168)
                .padding(.top, 12)
            VStack(spacing: 6) {
                Text(book.title)
                    .font(.title.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("detail-title")
                Text(book.authorText)
                    .font(.title3)
                    .foregroundStyle(Theme.textSecondary)
                let badges = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: 6))
                    : AnyLayout(HStackLayout(spacing: 14))
                badges {
                    if let status {
                        StatusLabel(status: status)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("detail-status")
                    }
                    if let rating = book.averageRating ?? book.ratingsAverage, rating > 0 {
                        RatingLabel(rating: rating, averageSuffix: " ortalama")
                            .font(.caption.weight(.semibold))
                    }
                }
                .padding(.top, 4)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 4)
        .background(alignment: .top) {
            LinearGradient(
                colors: [Theme.covers[book.paletteIndex(count: Theme.covers.count)].base.opacity(0.35), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 420)
            .padding(.top, -160)
        }
    }

    private func friendCard(_ friend: FriendBook) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(friend.friendName)
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
            Text(friend.summary)
                .font(.subheadline)
                .foregroundStyle(Theme.textPrimary)
            Text("Bu sayfadaki diğer durum, puan ve işlemler sana ait.")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("friend-context")
    }

    // MARK: - İşlemler

    @ViewBuilder
    private var actions: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
        layout {
            switch status {
            case .reading:
                Button("Okuma ekle") { isAddingEntry = true }
                    .buttonStyle(FilledButtonStyle())
                    .accessibilityIdentifier("add-entry")
                Button("Bitirdim") { isFinishing = true }
                    .buttonStyle(FilledButtonStyle(kind: .secondary))
            case .read:
                Button("Tekrar oku") { library.startReading(stored) }
                    .buttonStyle(FilledButtonStyle(kind: .secondary))
            case .wantToRead:
                Button("Okumaya başla") { library.startReading(stored) }
                    .buttonStyle(FilledButtonStyle())
                Button("Okudum") { isFinishing = true }
                    .buttonStyle(FilledButtonStyle(kind: .secondary))
            default:
                Button("Okumaya başla") { library.startReading(stored) }
                    .buttonStyle(FilledButtonStyle())
                Button("Okunacak") { library.addToWantToRead(stored) }
                    .buttonStyle(FilledButtonStyle(kind: .secondary))
                    .accessibilityLabel("Okunacaklara ekle")
            }
        }
        .disabled(library.isBusy(book.id))
        .sensoryFeedback(.success, trigger: status)
    }

    private var moreMenu: some View {
        Menu {
            Button("Kapağı değiştir", systemImage: "photo.on.rectangle") { isPickingCover = true }
            if status == nil {
                Button("Okudum", systemImage: "checkmark") { isFinishing = true }
            }
            if status == .reading {
                Button("Sayfa sayısını düzelt", systemImage: "number", action: beginEditingPageCount)
                Button("Okumayı bırak", systemImage: "trash", role: .destructive) { listToRemoveFrom = .currentlyReading }
            }
            if status == .wantToRead {
                Button("Listeden kaldır", systemImage: "bookmark.slash", role: .destructive) { listToRemoveFrom = .wantToRead }
            }
            if status == .read {
                Button("Okunanlardan kaldır", systemImage: "trash", role: .destructive) { listToRemoveFrom = .read }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("Diğer işlemler")
        .accessibilityIdentifier("more-menu")
    }

    private func beginEditingPageCount() {
        pageCountText = stored.pageCount.map(String.init) ?? ""
        isEditingPageCount = true
    }

    // MARK: - Değerlendirme

    private var evaluation: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Değerlendirmen")
            VStack(alignment: .leading, spacing: 12) {
                StarRating(rating: stored.userRating) { library.updateRating(for: stored, rating: $0) }
                if let review = stored.userReview, !review.isEmpty {
                    Text(review)
                        .font(.body)
                        .foregroundStyle(Theme.textPrimary)
                        .accessibilityIdentifier("review-text")
                }
                Button(reviewButtonTitle, systemImage: "square.and.pencil") { isReviewing = true }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                if let date = stored.readDate {
                    Text("\(date.longTurkishText) tarihinde bitirdin.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .cardStyle()
        }
    }

    private var reviewButtonTitle: String {
        if library.unsavedReviews[book.id] != nil { return "Kaydedilmeyen yorumu aç" }
        return stored.userReview == nil ? "Yorum yaz" : "Yorumu düzenle"
    }

    // MARK: - Bilgiler

    private var descriptionSection: some View {
        // Düğmesi olmayan kısa metin büyük yazıda da kesilmez
        let isCollapsible = detail.description.count > 220
        return VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Kitap hakkında")
            if let note = detail.descriptionLanguageNote {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
            }
            Text(detail.description)
                .font(.body)
                .foregroundStyle(Theme.textPrimary)
                .lineSpacing(3)
                .lineLimit(isCollapsible && !isDescriptionExpanded ? 5 : nil)
            if isCollapsible {
                Button(isDescriptionExpanded ? "Daha az göster" : "Devamını oku") {
                    withAnimation(.easeOut(duration: 0.2)) { isDescriptionExpanded.toggle() }
                }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
            }
        }
    }

    @ViewBuilder
    private var facts: some View {
        let items = factItems
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Künye")
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                        if index > 0 { Divider().overlay(Theme.separator) }
                        LabeledContent {
                            Text(item.value)
                                .foregroundStyle(Theme.textPrimary)
                                .multilineTextAlignment(.trailing)
                        } label: {
                            Text(item.label).foregroundStyle(Theme.textSecondary)
                        }
                        .font(.subheadline)
                        .padding(.vertical, 12)
                    }
                }
                .padding(.horizontal, Constants.UI.spacing)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: Constants.UI.cornerRadius, style: .continuous))
            }
        }
    }

    private var factItems: [(label: String, value: String)] {
        var items: [(label: String, value: String)] = []
        if let pages = stored.pageCount, pages > 0 { items.append(("Sayfa", "\(pages)")) }
        if let date = book.publishedDateText { items.append(("Yayın tarihi", date)) }
        if let publisher = book.publisher, !publisher.isEmpty { items.append(("Yayıncı", publisher)) }
        if !detail.subjects.isEmpty { items.append(("Tür", detail.subjects.prefix(3).joined(separator: ", "))) }
        if !book.language.isEmpty {
            items.append(("Dil", LanguagePreferenceManager.displayName(for: book.language)))
        }
        if let isbn = book.isbn, !isbn.isEmpty { items.append(("ISBN", isbn)) }
        return items
    }
}

// MARK: - Okuma günlüğü

private struct ReadingLogSection: View {
    let book: BookClass
    var onEditPageCount: (() -> Void)?
    var onDelete: ((ReadingEntry) -> Void)?

    @State private var entryToDelete: ReadingEntry?

    private var entries: [ReadingEntry] {
        (book.readingEntries ?? []).sorted { $0.date > $1.date }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Okuma günlüğü")
            VStack(alignment: .leading, spacing: 14) {
                if onDelete != nil {
                    VStack(alignment: .leading, spacing: 8) {
                        if book.pageCount ?? 0 > 0 {
                            ProgressLine(progress: book.progressFraction)
                        }
                        Text(book.progressText)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.textPrimary)
                            .accessibilityIdentifier("detail-progress")
                        if book.pageCount ?? 0 <= 0, let onEditPageCount {
                            Button("Toplam sayfa sayısını ekle", action: onEditPageCount)
                                .font(.subheadline.weight(.semibold))
                                .frame(minHeight: 44)
                        }
                    }
                }
                if entries.isEmpty {
                    Text("Henüz giriş yok. Okudukça ekle, ilerlemen burada birikir.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }
                ForEach(entries) { entry in
                    row(entry)
                }
            }
            .cardStyle()
        }
        .confirmationDialog(
            "Bu giriş silinsin mi?",
            isPresented: Binding(get: { entryToDelete != nil }, set: { if !$0 { entryToDelete = nil } }),
            titleVisibility: .visible,
            presenting: entryToDelete
        ) { entry in
            Button("Girişi sil", role: .destructive) { onDelete?(entry) }
            Button("Vazgeç", role: .cancel) {}
        } message: { entry in
            Text("\(entry.pagesRead) sayfa ilerlemenden düşülür." + (entry.note?.isEmpty == false ? " Bu girişteki notun da silinir." : ""))
        }
    }

    private func row(_ entry: ReadingEntry) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("\(entry.pagesRead) sayfa")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(entry.date.shortTurkishText)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                if let note = entry.note, !note.isEmpty {
                    Text(note)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if onDelete != nil {
                Button { entryToDelete = entry } label: {
                    Image(systemName: "trash")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(entry.date.shortTurkishText) tarihli \(entry.pagesRead) sayfalık girişi sil")
            }
        }
    }
}
