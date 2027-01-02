import PhotosUI
import SwiftUI

/// Kitabı elle ekler ya da kayıtlı kitabın bilgilerini düzeltir
struct BookFormSheet: View {
    /// nil ise yeni kitap
    let book: BookClass?
    let initialISBN: String

    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var authors: String
    @State private var pages: String
    @State private var publisher: String
    @State private var isbn: String
    @State private var photo: PhotosPickerItem?
    @State private var cover: (links: ImageLinks, image: UIImage)?
    @State private var coverFailed = false

    init(book: BookClass? = nil, title: String = "", isbn: String = "") {
        self.book = book
        initialISBN = isbn
        _title = State(initialValue: book?.title ?? title)
        _authors = State(initialValue: book?.authors.joined(separator: ", ") ?? "")
        _pages = State(initialValue: book?.pageCount.map(String.init) ?? "")
        _publisher = State(initialValue: book?.publisher ?? "")
        _isbn = State(initialValue: book?.isbn ?? isbn)
    }

    private var authorList: [String] { authors.split(separator: ",").map { String($0).trimmed }.filter { !$0.isEmpty } }
    private var pageCount: Int? { Int(pages.trimmed) }
    private var isPageCountValid: Bool {
        if pages.trimmed.isEmpty { return true }
        guard let pageCount, (1..<100_000).contains(pageCount) else { return false }
        return book?.readingStatus == .read || book?.readingUnit == .minutes || pageCount >= (book?.currentPage ?? 0)
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        TextField("Kitabın adı", text: $title).accessibilityIdentifier("form-title")
                        TextField("Yazar (birden çoksa virgülle ayır)", text: $authors).accessibilityIdentifier("form-authors")
                    }
                    Section {
                        TextField("Sayfa sayısı", text: $pages).keyboardType(.numberPad).accessibilityIdentifier("form-pages")
                        TextField("Yayınevi", text: $publisher)
                        TextField("ISBN", text: $isbn).keyboardType(.asciiCapable).autocorrectionDisabled()
                    } footer: {
                        if !isPageCountValid {
                            Text("Sayfa sayısı okuduğun yerden az olamaz.").foregroundStyle(Theme.destructive)
                        }
                    }
                    Section {
                        PhotosPicker(selection: $photo, matching: .images) {
                            Label(cover == nil ? "Kapak fotoğrafı seç" : "Kapak fotoğrafını değiştir", systemImage: "photo")
                        }
                        if let cover {
                            Image(uiImage: cover.image).resizable().scaledToFit().frame(height: 120)
                                .accessibilityLabel("Seçilen kapak")
                        }
                    } footer: {
                        Text(coverFailed ? "Fotoğraf okunamadı. Başka bir fotoğraf dene." : "Seçtiğin fotoğraf arkadaşlarına gösterilmez.")
                            .foregroundStyle(coverFailed ? Theme.destructive : Theme.textSecondary)
                    }
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle(book == nil ? "Kitap ekle" : "Bilgileri düzelt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet", action: save)
                        .disabled(title.trimmed.isEmpty || !isPageCountValid)
                        .accessibilityIdentifier("save-book")
                }
            }
            .discardGuard(hasChanges: title.trimmed != (book?.title ?? "") && !title.trimmed.isEmpty)
        }
        .onChange(of: photo) { loadCover() }
    }

    private func save() {
        let publisher = publisher.trimmed.isEmpty ? nil : String(publisher.trimmed.prefix(200))
        let isbn = isbn.trimmed.isEmpty ? nil : String(isbn.trimmed.prefix(20))
        let title = String(title.trimmed.prefix(300)), authors = Array(authorList.prefix(10)).map { String($0.prefix(120)) }
        if let book {
            library.update(book, .details(title: title, authors: authors, publisher: publisher, isbn: isbn, pageCount: pageCount))
            if let cover { library.updateCover(for: book, imageLinks: cover.links) }
        } else {
            library.addToWantToRead(BookClass(
                id: BookClass.localIdPrefix + UUID().uuidString, title: title, authors: authors, description: "",
                imageLinks: cover?.links, averageRating: nil, language: "", publishedDate: "", publisher: publisher, categories: nil,
                pageCount: pageCount, isbn: isbn, industryIdentifiers: nil, userRating: nil, userReview: nil,
                ratingsAverage: nil, firstPublishYear: nil, editionCount: nil, authorKey: nil
            ))
        }
        dismiss()
    }

    private func loadCover() {
        guard let photo else { return }
        coverFailed = false
        photo.loadTransferable(type: Data.self) { result in
            let image = (try? result.get()).flatMap { UIImage(data: $0) }
            let url = image?.coverDataURL
            DispatchQueue.main.async {
                if let image, let url {
                    cover = (ImageLinks(smallThumbnail: nil, thumbnail: url), image)
                } else {
                    coverFailed = true
                }
            }
        }
    }
}

extension UIImage {
    /// Kayıtla birlikte saklanacak kadar küçük kapak (en çok ~60 KB)
    var coverDataURL: String? {
        let target = CGSize(width: 240, height: (240 * size.height / max(size.width, 1)).rounded())
        guard target.height > 0, target.height < 1_000 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: target, format: format).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
        return [0.7, 0.45, 0.25].lazy
            .compactMap { small.jpegData(compressionQuality: $0) }
            .first { $0.count <= 45_000 }
            .map { "data:image/jpeg;base64," + $0.base64EncodedString() }
    }
}
