import SwiftUI

/// Bütün kitaplardaki not ve alıntılar
struct NotesView: View {
    enum Kind: String, CaseIterable, Identifiable {
        case all = "Hepsi"
        case notes = "Notlar"
        case quotes = "Alıntılar"

        var id: String { rawValue }
    }

    @EnvironmentObject private var library: LibraryViewModel
    @State private var searchText = ""
    @State private var kind: Kind = .all

    private var notes: [ReadingStats.Note] {
        library.stats.notes.filter { note in
            (kind == .all || note.isQuote == (kind == .quotes)) && note.matches(searchText)
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                Picker("Tür", selection: $kind) {
                    ForEach(Kind.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                let visible = notes
                if visible.isEmpty {
                    MessageState(
                        title: library.stats.notes.isEmpty ? "Henüz notun yok" : "Eşleşen not yok",
                        message: library.stats.notes.isEmpty ? "Okuma eklerken ya da kitap sayfasından not ve alıntı ekleyebilirsin." : "Aramayı değiştirip tekrar dene.",
                        systemImage: "quote.bubble"
                    )
                }
                ForEach(visible) { NoteCard(note: $0) }
            }
            .padding(.horizontal, Constants.UI.spacing)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle("Notlar")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Not, kitap veya yazar")
    }
}

struct NoteCard: View {
    let note: ReadingStats.Note
    var lineLimit: Int?

    var body: some View {
        NavigationLink(value: note.book) {
            VStack(alignment: .leading, spacing: 8) {
                Text(note.isQuote ? "“\(note.text)”" : note.text)
                    .font(note.isQuote ? .body.italic() : .body)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(lineLimit)
                Text("\(note.book.title) · \(note.date.shortTurkishText)")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            .multilineTextAlignment(.leading)
            .cardStyle()
        }
        .buttonStyle(.plain)
        .contextMenu {
            ShareLink(item: "\(note.isQuote ? "“\(note.text)”" : note.text)\n\(note.book.title), \(note.book.authorText)")
        }
    }
}

extension ReadingStats.Note {
    func matches(_ searchText: String) -> Bool {
        let tokens = BookListFilter.normalized(searchText).split(whereSeparator: \.isWhitespace)
        let haystack = BookListFilter.normalized(([text, book.title] + book.authors).joined(separator: " "))
        return tokens.allSatisfy { haystack.contains($0) }
    }
}
