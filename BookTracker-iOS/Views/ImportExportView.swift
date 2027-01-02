import SwiftUI
import UniformTypeIdentifiers

/// Goodreads CSV'sini içe alır, kütüphaneyi CSV olarak dışa verir
struct ImportExportView: View {
    @EnvironmentObject private var library: LibraryViewModel
    @State private var isPicking = false
    @State private var isWorking = false
    @State private var pending: [ListedBook] = []
    @State private var message: String?
    @State private var exportURL: URL?

    private var allBooks: [ListedBook] {
        BookList.allCases.flatMap { list in library.books(in: list).map { ListedBook(list: list, book: $0) } }
    }

    var body: some View {
        List {
            Group {
                Section {
                    Button("CSV dosyası seç", systemImage: "square.and.arrow.down") { isPicking = true }
                        .disabled(isWorking)
                        .accessibilityIdentifier("import-csv")
                } header: {
                    Text("İçe aktar")
                } footer: {
                    Text("Goodreads'te My Books > Import and export sayfasından indirdiğin dosyayı seç. Kütüphanende zaten olan kitaplar atlanır.")
                }
                Section {
                    if let exportURL {
                        ShareLink(item: exportURL) { Label("CSV dosyasını paylaş", systemImage: "square.and.arrow.up") }
                            .accessibilityIdentifier("export-csv")
                    } else {
                        Text("Dışa aktarılacak kitap yok").foregroundStyle(Theme.textSecondary)
                    }
                } header: {
                    Text("Dışa aktar")
                } footer: {
                    Text("Listelerin, puanların, yorumların, etiketlerin ve notların dosyaya yazılır.")
                }
                if isWorking { ProgressView("Kitaplar ekleniyor") }
                if let message {
                    Text(message).foregroundStyle(Theme.textPrimary).accessibilityIdentifier("import-result")
                }
            }
            .listRowBackground(Theme.card)
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle("Verilerim")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: prepareExport)
        .fileImporter(isPresented: $isPicking, allowedContentTypes: [.commaSeparatedText, .plainText], onCompletion: read)
        .alert("\(pending.count) kitap bulundu", isPresented: Binding(get: { !pending.isEmpty }, set: { if !$0 { pending = [] } })) {
            Button("İçe aktar", action: runImport)
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Kütüphanende olmayanlar eklenecek.")
        }
    }

    private func prepareExport() {
        let books = allBooks
        guard !books.isEmpty else { return }
        let url = URL.temporaryDirectory.appending(path: "BookTracker.csv")
        do {
            try LibraryCSV.export(books).write(to: url, atomically: true, encoding: .utf8)
            exportURL = url
        } catch {
            message = "Dışa aktarma dosyası hazırlanamadı."
        }
    }

    private func read(_ result: Result<URL, Error>) {
        message = nil
        do {
            let url = try result.get()
            let hasAccess = url.startAccessingSecurityScopedResource()
            defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
            pending = try LibraryCSV.books(from: Data(contentsOf: url))
            if pending.isEmpty { message = "Dosyada kitap bulunamadı." }
        } catch {
            message = (error as? LibraryCSV.ImportError)?.errorDescription ?? "Dosya okunamadı. Tekrar dene."
        }
    }

    private func runImport() {
        let books = pending
        isWorking = true
        library.importBooks(books) { count in
            isWorking = false
            guard let count else {
                message = library.actionErrorMessage ?? "Kitaplar eklenemedi. Tekrar dene."
                return
            }
            let skipped = books.count - count
            message = "\(count) kitap eklendi." + (skipped > 0 ? " \(skipped) kitap zaten vardı, atlandı." : "")
            prepareExport()
        }
    }
}
