import SwiftUI

struct LibraryView: View {
    @Binding var section: BookList
    let onDiscover: () -> Void

    @EnvironmentObject private var library: LibraryViewModel
    @State private var searchText = ""
    @State private var filter = BookListFilter()
    @State private var entryBook: BookClass?
    @State private var finishingBook: BookClass?
    @State private var removal: (book: BookClass, list: BookList)?
    @State private var isAddingBook = false
    @State private var isSorting = false

    private var books: [BookClass] { library.books(in: section) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Constants.UI.spacing) {
                    sectionPicker
                    content
                }
                .padding(.horizontal, Constants.UI.spacing)
                .padding(.bottom, 24)
            }
            .screenBackground()
            .navigationTitle("Kütüphane")
            .navigationDestination(for: BookClass.self) { BookDetailView(book: $0) }
            .navigationDestination(for: BuddyReadLink.self) { BuddyReadView(id: $0.id) }
            .searchable(text: $searchText, prompt: "Kitap veya yazar")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Elle kitap ekle", systemImage: "plus") { isAddingBook = true }
                        .accessibilityIdentifier("add-manually")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    BookFilterMenu(filter: $filter, books: books, defaultSortTitle: section.defaultSortTitle)
                        .disabled(books.isEmpty)
                }
            }
        }
        .onChange(of: section) { filter.clearFilters() }
        .sheet(item: $entryBook) { ReadingEntrySheet(book: $0) }
        .sheet(item: $finishingBook) { FinishBookSheet(book: $0) }
        .sheet(isPresented: $isAddingBook) { BookFormSheet() }
        .sheet(isPresented: $isSorting) { QueueSheet() }
        .confirmationDialog(
            removal.map { "“\($0.book.title)” kaldırılsın mı?" } ?? "",
            isPresented: Binding(get: { removal != nil }, set: { if !$0 { removal = nil } }),
            titleVisibility: .visible,
            presenting: removal
        ) { item in
            Button("Kaldır", role: .destructive) { library.remove(item.book, from: item.list) }
            Button("Vazgeç", role: .cancel) {}
        } message: { item in
            Text(item.list.removalWarning)
        }
    }

    private var sectionPicker: some View {
        Picker("Liste", selection: $section) {
            Text("Okunuyor").tag(BookList.currentlyReading)
            Text("Okunacak").tag(BookList.wantToRead)
            Text("Okundu").tag(BookList.read)
            Text("Yarım").tag(BookList.abandoned)
        }
        .pickerStyle(.segmented)
    }

    @ViewBuilder
    private var content: some View {
        let visible = filter.apply(to: books, searchText: searchText)

        if let message = library.errorMessage {
            MessageState(title: "Kitapların yüklenemedi", message: message, systemImage: "wifi.exclamationmark", actionTitle: "Tekrar dene", action: library.reload)
        } else if library.isLoading {
            ProgressView().controlSize(.large).frame(maxWidth: .infinity, minHeight: 280)
        } else if books.isEmpty {
            MessageState(title: section.emptyTitle, message: section.emptyMessage, systemImage: section.emptyImage, actionTitle: "Kitap bul", action: onDiscover)
        } else if visible.isEmpty {
            MessageState(title: "Eşleşen kitap yok", message: "Aramayı değiştir ya da filtreleri temizle.", systemImage: "line.3.horizontal.decrease", actionTitle: "Temizle") {
                searchText = ""
                filter.clearFilters()
            }
        } else {
            LazyVStack(spacing: 10) {
                HStack {
                    Text("\(visible.count) kitap")
                    Spacer()
                    if filter.isFiltering {
                        Button("Filtreleri temizle") { filter.clearFilters() }
                            .fontWeight(.semibold)
                    } else if section == .wantToRead, books.count > 1, filter.sort == .relevance {
                        Button("Sırayı düzenle") { isSorting = true }
                            .fontWeight(.semibold)
                            .accessibilityIdentifier("sort-queue")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)

                ForEach(visible) { book in
                    NavigationLink(value: book) {
                        BookRow(book: book, status: section == .currentlyReading ? .reading : nil, showsProgress: section == .abandoned)
                            .cardStyle(padding: 12)
                    }
                    .buttonStyle(.plain)
                    .contextMenu { actions(for: book) }
                    .accessibilityIdentifier("book-\(book.id)")
                }
            }
        }
    }

    @ViewBuilder
    private func actions(for book: BookClass) -> some View {
        switch section {
        case .currentlyReading:
            Button("Okuma ekle", systemImage: "plus") { entryBook = book }
            Button("Bitirdim", systemImage: "checkmark") { finishingBook = book }
            Button("Yarım bıraktım", systemImage: "pause.circle") { library.abandon(book) }
        case .wantToRead:
            Button("Okumaya başla", systemImage: "book") { library.startReading(book) }
            Button("Okudum", systemImage: "checkmark") { finishingBook = book }
        case .abandoned:
            Button("Okumaya devam et", systemImage: "book") { library.startReading(book) }
        case .read:
            Button("Tekrar oku", systemImage: "arrow.counterclockwise") { library.startReading(book) }
        }
        Button("Listeden kaldır", systemImage: "trash", role: .destructive) { removal = (book, section) }
    }
}

extension BookList {
    var removalWarning: String {
        switch self {
        case .read: return "Puanın, yorumun ve bu kitaba ait okuma günlüğün silinir."
        case .currentlyReading, .abandoned: return "İlerlemen ve okuma günlüğün silinir."
        case .wantToRead: return "Kitap okunacaklar listenden çıkar."
        }
    }

    /// `LibraryViewModel`'in listeleri verdiği sıra
    fileprivate var defaultSortTitle: String {
        switch self {
        case .read: return "Son bitirilen"
        case .currentlyReading: return "Son okunan"
        case .wantToRead: return "Okuma sırası"
        case .abandoned: return "Son okunan"
        }
    }

    fileprivate var emptyTitle: String {
        switch self {
        case .read: return "Bitirdiğin kitaplar burada"
        case .currentlyReading: return "Şu an okuduğun kitap yok"
        case .wantToRead: return "Okunacaklar listen boş"
        case .abandoned: return "Yarım bıraktığın kitap yok"
        }
    }

    fileprivate var emptyMessage: String {
        switch self {
        case .read: return "Bir kitabı bitirdiğinde puanın ve notlarınla burada saklanır."
        case .currentlyReading: return "Bir kitaba başladığında kaldığın sayfayı buradan takip edersin."
        case .abandoned: return "Bıraktığın kitaplar ilerlemesi ve notlarıyla burada durur; istediğinde devam edersin."
        case .wantToRead: return "Merak ettiğin kitapları kaydet, sıradakini seçmek kolaylaşsın."
        }
    }

    fileprivate var emptyImage: String {
        switch self {
        case .read: return "checkmark.circle"
        case .currentlyReading: return "book"
        case .wantToRead: return "bookmark"
        case .abandoned: return "pause.circle"
        }
    }
}
