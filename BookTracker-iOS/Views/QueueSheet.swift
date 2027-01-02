import SwiftUI

/// Okunacakların sırasını sürükleyerek belirler
struct QueueSheet: View {
    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var books: [BookClass] = []

    var body: some View {
        NavigationStack {
            List {
                ForEach(books) { book in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(book.title).font(.headline).foregroundStyle(Theme.textPrimary)
                        Text(book.authorText).font(.subheadline).foregroundStyle(Theme.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                .onMove { books.move(fromOffsets: $0, toOffset: $1) }
                .listRowBackground(Theme.card)
            }
            .environment(\.editMode, .constant(.active))
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Okuma sırası")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        library.saveQueue(books)
                        dismiss()
                    }
                    .accessibilityIdentifier("save-queue")
                }
            }
        }
        .onAppear { books = library.wantToReadBooks }
    }
}
