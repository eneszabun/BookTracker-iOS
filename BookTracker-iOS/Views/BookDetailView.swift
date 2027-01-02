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
    @State private var isEditingTotal = false
    @State private var isAddingNote = false
    @State private var isInviting = false
    @EnvironmentObject private var social: SocialViewModel
    @State private var isEditingDates = false
    @State private var isEditingTags = false
    @State private var isEditingDetails = false
    @State private var editedEntry: ReadingEntry?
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
    /// Kitabın kendisi listelerde yokken kayıtlı olan başka baskısı
    private var otherEdition: BookClass? {
        status == nil ? library.savedEdition(of: book).flatMap { $0.id == book.id ? nil : $0 } : nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                if let friend {
                    friendCard(friend).padding(.horizontal, Constants.UI.spacing)
                }
                if let otherEdition, let otherStatus = library.status(of: otherEdition.id) {
                    editionCard(otherEdition, status: otherStatus).padding(.horizontal, Constants.UI.spacing)
                }
                actions
                    .padding(.horizontal, Constants.UI.spacing)
                if status == .reading, let read = social.buddyRead(for: stored) {
                    BuddyReadRow(read: read).padding(.horizontal, Constants.UI.spacing)
                }
                if let tags = stored.tags, !tags.isEmpty {
                    Label(tags.joined(separator: ", "), systemImage: "tag")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.horizontal, Constants.UI.spacing)
                        .accessibilityIdentifier("detail-tags")
                }
                if status == .read {
                    evaluation.padding(.horizontal, Constants.UI.spacing)
                }
                if status == .reading || status == .abandoned || (status == .read && stored.readingEntries?.isEmpty == false) {
                    ReadingLogSection(
                        book: stored,
                        showsProgress: status != .read,
                        onEditTotal: { isEditingTotal = true },
                        onEdit: { editedEntry = $0 },
                        onDelete: { library.removeReadingEntry($0.id, from: stored) }
                    )
                    .padding(.horizontal, Constants.UI.spacing)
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
        .onChange(of: detail.suggestedPageCount) { fillMissingPageCount() }
        .onChange(of: status) { fillMissingPageCount() }
        .sheet(isPresented: $isInviting) { BuddyPickerSheet(book: stored) }
        .sheet(isPresented: $isAddingNote) { NoteSheet(book: stored) }
        .sheet(isPresented: $isEditingDates) { FinishBookSheet(book: stored, isEditingDates: true) }
        .sheet(isPresented: $isEditingTags) { TagsSheet(book: stored) }
        .sheet(isPresented: $isEditingDetails) { BookFormSheet(book: stored) }
        .sheet(item: $editedEntry) { EditEntrySheet(book: stored, entry: $0) }
        .totalEditor(isPresented: $isEditingTotal, book: stored)
        .sheet(isPresented: $isAddingEntry) { ReadingEntrySheet(book: stored) }
        .sheet(isPresented: $isFinishing) { FinishBookSheet(book: stored) }
        .sheet(isPresented: $isReviewing) { ReviewSheet(book: stored, draft: library.unsavedReviews[book.id]) }
        .sheet(isPresented: $isPickingCover) {
            CoverPickerSheet(detail: detail, current: stored.displayImageURL, onSelect: setCover)
        }
        .onChange(of: detail.suggestedCover?.thumbnail) {
            if stored.displayImageURL == nil, let cover = detail.suggestedCover { setCover(cover) }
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

    /// Kaynağın vermediği sayfa sayısı başka baskıdan tamamlanır; kullanıcının girdiği değere dokunulmaz
    private func fillMissingPageCount() {
        guard let pages = detail.suggestedPageCount, status == .reading || status == .wantToRead,
              stored.pageCount ?? 0 <= 0, pages >= (stored.readingUnit == .pages ? stored.currentPage ?? 0 : 0) else { return }
        library.update(stored, .pageCount(pages))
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
                Text(stored.title)
                    .font(.title.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("detail-title")
                Text(stored.authorText)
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

    private func editionCard(_ edition: BookClass, status: ReadingStatus) -> some View {
        NavigationLink(value: edition) {
            HStack(spacing: 12) {
                BookRow(book: edition, status: status)
                Image(systemName: "chevron.right").foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
        .safeAreaInset(edge: .top, spacing: 10) {
            Text("Bu eserin başka bir baskısı kütüphanende")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .cardStyle()
        .accessibilityIdentifier("other-edition")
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
            case .abandoned:
                Button("Devam et") { library.startReading(stored) }
                    .buttonStyle(FilledButtonStyle())
                Button("Bitirdim") { isFinishing = true }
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
            if let status {
                if status != .wantToRead {
                    Button("Not ekle", systemImage: "note.text.badge.plus") { isAddingNote = true }
                }
                Button("Etiketler", systemImage: "tag") { isEditingTags = true }
                Button("Bilgileri düzelt", systemImage: "pencil") { isEditingDetails = true }
                let isHidden = stored.isHidden == true
                Button(isHidden ? "Arkadaşlara göster" : "Arkadaşlardan gizle", systemImage: isHidden ? "eye" : "eye.slash") {
                    library.update(stored, .hidden(!isHidden))
                }
            }
            if status == .reading || status == .wantToRead {
                unitButton
            }
            if status == .reading, !social.friends.isEmpty, social.buddyRead(for: stored) == nil {
                Button("Birlikte oku", systemImage: "person.2") { isInviting = true }
            }
            if status == .reading {
                Button(stored.readingUnit == .pages ? "Sayfa sayısını düzelt" : "Süreyi düzelt", systemImage: "number") { isEditingTotal = true }
                Button("Yarım bıraktım", systemImage: "pause.circle") { library.abandon(stored) }
                Button("İlerlemeyi sil", systemImage: "trash", role: .destructive) { listToRemoveFrom = .currentlyReading }
            }
            if status == .abandoned {
                Button("Listeden kaldır", systemImage: "trash", role: .destructive) { listToRemoveFrom = .abandoned }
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

    /// Sayfa ve dakika birbirine çevrilemez; birim yalnızca ilerleme yokken değişir
    @ViewBuilder
    private var unitButton: some View {
        if (stored.currentPage ?? 0) == 0 {
            let isPages = stored.readingUnit == .pages
            Button(isPages ? "Sesli kitap: dakikayla takip et" : "Sayfayla takip et", systemImage: isPages ? "headphones" : "book") {
                library.update(stored, .unit(isPages ? .minutes : .pages))
            }
        }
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
                Text(stored.readDate.map { "\($0.longTurkishText) tarihinde bitirdin." } ?? "Bitiş tarihi bilinmiyor.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityIdentifier("finish-date")
                Button("Tarihleri düzelt", systemImage: "calendar") { isEditingDates = true }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                ForEach((stored.pastReadings ?? []).reversed()) { reading in
                    Text("Önceki okuma: " + (reading.finishedDate?.longTurkishText ?? "tarihi bilinmiyor") + (reading.rating.map { " · Puanın \($0)" } ?? ""))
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
                if let url = book.sourceURL {
                    // Google Books kullanım koşulları kitabın kendi sayfasına görünür bağlantı ister
                    Link(destination: url) {
                        Label(book.isFromOpenLibrary ? "Open Library'de gör" : "Google Books'ta gör", systemImage: "arrow.up.right.square")
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("source-link")
                }
            }
        }
    }

    private var factItems: [(label: String, value: String)] {
        var items: [(label: String, value: String)] = []
        if let pages = stored.pageCount, pages > 0 { items.append(("Sayfa", "\(pages)")) }
        if let date = book.publishedDateText { items.append(("Yayın tarihi", date)) }
        if let publisher = stored.publisher, !publisher.isEmpty { items.append(("Yayıncı", publisher)) }
        if !detail.subjects.isEmpty { items.append(("Tür", detail.subjects.prefix(3).joined(separator: ", "))) }
        if !book.language.isEmpty {
            items.append(("Dil", LanguagePreferenceManager.displayName(for: book.language)))
        }
        if let isbn = stored.isbn, !isbn.isEmpty { items.append(("ISBN", isbn)) }
        return items
    }
}

// MARK: - Okuma günlüğü

private struct ReadingLogSection: View {
    let book: BookClass
    let showsProgress: Bool
    let onEditTotal: () -> Void
    let onEdit: (ReadingEntry) -> Void
    let onDelete: (ReadingEntry) -> Void

    @State private var entryToDelete: ReadingEntry?

    private var entries: [ReadingEntry] {
        (book.readingEntries ?? []).sorted { $0.date > $1.date }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Okuma günlüğü")
            VStack(alignment: .leading, spacing: 14) {
                if showsProgress { progress }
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
            Button("Girişi sil", role: .destructive) { onDelete(entry) }
            Button("Vazgeç", role: .cancel) {}
        } message: { entry in
            Text(deletionWarning(for: entry))
        }
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: 8) {
            if book.totalAmount ?? 0 > 0 {
                ProgressLine(progress: book.progressFraction)
            }
            Text(book.progressText)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.textPrimary)
                .accessibilityIdentifier("detail-progress")
            if let date = book.estimatedFinish() {
                Text("Bu hızla tahmini bitiş: \(date.shortTurkishText)")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityIdentifier("estimated-finish")
            }
            if let start = book.startPage, start > 0 {
                Text("Takip \(start). \(book.readingUnit.name)dan başladı.")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            if book.totalAmount ?? 0 <= 0 {
                Button(book.readingUnit == .pages ? "Toplam sayfa sayısını ekle" : "Toplam süreyi ekle", action: onEditTotal)
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
        }
    }

    private func deletionWarning(for entry: ReadingEntry) -> String {
        let amount = entry.pagesRead > 0 && showsProgress ? "\(amountText(entry)) ilerlemenden düşülür." : ""
        return [amount, entry.note?.isEmpty == false ? "Bu girişteki notun da silinir." : ""].filter { !$0.isEmpty }.joined(separator: " ")
    }

    private func amountText(_ entry: ReadingEntry) -> String {
        entry.pagesRead > 0 ? "\(entry.pagesRead) \((entry.unit ?? .pages).name)" : (entry.isQuote == true ? "Alıntı" : "Not")
    }

    private func row(_ entry: ReadingEntry) -> some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                Text(amountText(entry))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(entry.date.shortTurkishText)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                if let note = entry.note, !note.isEmpty {
                    Text(entry.isQuote == true ? "“\(note)”" : note)
                        .font(entry.isQuote == true ? .subheadline.italic() : .subheadline)
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            let description = "\(entry.date.shortTurkishText) tarihli " + (entry.pagesRead > 0 ? "\(entry.pagesRead) \((entry.unit ?? .pages).name)lık girişi" : "notu")
            iconButton("pencil", label: description + " düzelt") { onEdit(entry) }
            iconButton("trash", label: description + " sil") { entryToDelete = entry }
        }
    }

    private func iconButton(_ image: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: image)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
