import SwiftUI

/// Okuma günlüğüne giriş ekleme formu
struct ReadingEntrySheet: View {
    let book: BookClass

    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var input = ReadingEntryInput()
    @State private var note = ""
    @FocusState private var isPageFocused: Bool

    private var stored: BookClass { library.storedVersion(of: book) }

    private var validation: ReadingEntryInput.Validation {
        input.validate(currentPage: stored.currentPage ?? 0, pageCount: stored.pageCount)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        BookCover(book: stored, width: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(stored.title).font(.headline).lineLimit(2)
                            Text(stored.progressText).font(.subheadline).foregroundStyle(Theme.textSecondary)
                        }
                    }

                    Picker("Giriş türü", selection: $input.mode) {
                        ForEach(ReadingEntryInput.Mode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 8) {
                        TextField("0", text: $input.text)
                            .font(.system(.largeTitle, design: .rounded).weight(.bold))
                            .multilineTextAlignment(.center)
                            .keyboardType(.numberPad)
                            .focused($isPageFocused)
                            .accessibilityLabel(input.mode.rawValue)
                            .accessibilityIdentifier("page-field")
                            .cardStyle()
                        hint
                    }

                    TextField("Not ekle (isteğe bağlı)", text: $note, axis: .vertical)
                        .lineLimit(2...6)
                        .accessibilityIdentifier("note-field")
                        .cardStyle()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
            // Klavye açıkken küçük ekranlarda da görünür kalır
            .safeAreaInset(edge: .bottom) {
                Button(saveTitle, action: save)
                    .buttonStyle(FilledButtonStyle())
                    .disabled(!canSave)
                    .accessibilityIdentifier("save-entry")
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Theme.background)
            }
            .screenBackground()
            .navigationTitle("Okuma ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
            }
        }
        .presentationDetents([.large])
        .onAppear { isPageFocused = true }
    }

    @ViewBuilder
    private var hint: some View {
        if let message = library.actionErrorMessage {
            Text(message).foregroundStyle(Theme.destructive).font(.subheadline)
        } else {
            switch validation {
            case .empty:
                Text(input.mode == .currentPage ? "Şu an kaçıncı sayfadasın?" : "Bu oturumda kaç sayfa okudun?")
                    .foregroundStyle(Theme.textSecondary).font(.subheadline)
            case .invalid(let message):
                Text(message)
                    .foregroundStyle(Theme.destructive).font(.subheadline)
                    .accessibilityIdentifier("entry-error")
            case .valid(let pages, let finishes):
                Text(finishes ? "\(pages) sayfa daha: kitap bitiyor!" : "\(pages) sayfa eklenecek.")
                    .foregroundStyle(Theme.textSecondary).font(.subheadline)
            }
        }
    }

    private var saveTitle: String {
        if case .valid(_, true) = validation { return "Kaydet ve kitabı bitir" }
        return "Kaydet"
    }

    private var canSave: Bool {
        guard case .valid = validation else { return false }
        return !library.isBusy(book.id)
    }

    private func save() {
        guard case .valid(let pages, _) = validation else { return }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        library.addReadingEntry(for: stored, pagesRead: pages, note: trimmed.isEmpty ? nil : trimmed) { updated in
            if updated != nil { dismiss() }
        }
    }
}

/// Bitiş tarihini sorup kitabı "Okundu"ya taşır
struct FinishBookSheet: View {
    let book: BookClass

    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("“\(book.title)” kitabını ne zaman bitirdin?")
                        .font(.headline)
                    DatePicker("Bitiş tarihi", selection: $date, in: ...Date(), displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .cardStyle(padding: 8)
                    if let message = library.actionErrorMessage {
                        Text(message).font(.subheadline).foregroundStyle(Theme.destructive)
                    }
                    Button("Okundu olarak kaydet") {
                        library.markAsRead(library.storedVersion(of: book), readDate: date) { updated in
                            if updated != nil { dismiss() }
                        }
                    }
                    .buttonStyle(FilledButtonStyle())
                    .disabled(library.isBusy(book.id))
                    .accessibilityIdentifier("save-finish")
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle("Kitabı bitir")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
            }
        }
        .presentationDetents([.large])
    }
}

struct ReviewSheet: View {
    let book: BookClass

    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @FocusState private var isFocused: Bool

    init(book: BookClass) {
        self.book = book
        _text = State(initialValue: book.userReview ?? "")
    }

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .focused($isFocused)
                .scrollContentBackground(.hidden)
                .padding(12)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: Constants.UI.cornerRadius, style: .continuous))
                .padding(16)
                .accessibilityLabel("Yorum")
                .accessibilityIdentifier("review-field")
                .screenBackground()
                .navigationTitle("Yorumun")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Kaydet") {
                            library.updateReview(for: book, review: text)
                            dismiss()
                        }
                    }
                }
        }
        .onAppear { isFocused = true }
    }
}
