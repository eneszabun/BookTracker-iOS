import SwiftUI

/// Okuma günlüğüne giriş ekleme formu
struct ReadingEntrySheet: View {
    let book: BookClass

    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var input = ReadingEntryInput()
    @State private var note = ""
    @State private var isQuote = false
    @State private var date = Date()
    /// Takibe kitabın ortasından başlanıyor; girilen yer bugünün okuması sayılmaz
    @State private var isStartPage = false
    @State private var isEditingTotal = false
    @FocusState private var isPageFocused: Bool

    private var stored: BookClass { library.storedVersion(of: book) }
    private var unit: ReadingUnit { stored.readingUnit }
    private var canSetStartPage: Bool {
        (stored.currentPage ?? 0) == 0 && (stored.readingEntries ?? []).isEmpty && input.mode != .pagesRead
    }
    private var savesStartPage: Bool { canSetStartPage && isStartPage }

    private var validation: ReadingEntryInput.Validation {
        input.validate(currentPage: stored.currentPage ?? 0, pageCount: stored.totalAmount, unit: unit)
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
                        ForEach(ReadingEntryInput.Mode.allCases) { Text($0.title(for: unit)).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 8) {
                        TextField("0", text: $input.text)
                            .font(.system(.largeTitle, design: .rounded).weight(.bold))
                            .multilineTextAlignment(.center)
                            .keyboardType(.numberPad)
                            .focused($isPageFocused)
                            .accessibilityLabel(input.mode.title(for: unit))
                            .accessibilityIdentifier("page-field")
                            .cardStyle()
                        hint
                    }

                    if canSetStartPage {
                        Toggle("Buraya kadar olanı önceden okumuştum", isOn: $isStartPage)
                            .font(.subheadline)
                            .accessibilityIdentifier("start-page-toggle")
                    }
                    if !savesStartPage {
                        NoteFields(note: $note, isQuote: $isQuote, title: "Not (isteğe bağlı)")
                        DatePicker("Okuma tarihi", selection: $date, in: ...Date(), displayedComponents: .date)
                            .font(.subheadline)
                            .accessibilityIdentifier("entry-date")
                    }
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
            .discardGuard(hasChanges: !note.trimmed.isEmpty)
            .totalEditor(isPresented: $isEditingTotal, book: stored)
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
                Text(emptyHint).foregroundStyle(Theme.textSecondary).font(.subheadline)
            case .invalid(let message):
                Text(message)
                    .foregroundStyle(Theme.destructive).font(.subheadline)
                    .accessibilityIdentifier("entry-error")
                if input.exceedsTotal(currentPage: stored.currentPage ?? 0, total: stored.totalAmount) || (input.mode == .percent && stored.totalAmount ?? 0 <= 0) {
                    Button("Kitabın \(unit.name) sayısını güncelle") { isEditingTotal = true }
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("fix-total")
                }
            case .valid(let pages, let finishes):
                Text(validHint(pages, finishes)).foregroundStyle(Theme.textSecondary).font(.subheadline)
            }
        }
    }

    private var emptyHint: String {
        switch input.mode {
        case .currentPage: return "Şu an kaçıncı \(unit.name)dasın?"
        case .pagesRead: return unit == .pages ? "Bu oturumda kaç sayfa okudun?" : "Bu oturumda kaç dakika dinledin?"
        case .percent: return "Kitabın yüzde kaçındasın?"
        }
    }

    private func validHint(_ amount: Int, _ finishes: Bool) -> String {
        if savesStartPage { return "Takip \(amount). \(unit.name)dan başlayacak; günlüğe yazılmayacak." }
        return finishes ? "\(amount) \(unit.name) daha: kitap bitiyor!" : "\(amount) \(unit.name) eklenecek."
    }

    private var saveTitle: String {
        if savesStartPage { return "Buradan başla" }
        if case .valid(_, true) = validation { return "Kaydet ve kitabı bitir" }
        return "Kaydet"
    }

    private var canSave: Bool {
        guard case .valid(_, let finishes) = validation, !(savesStartPage && finishes) else { return false }
        return !library.isBusy(book.id)
    }

    private func save() {
        guard case .valid(let amount, _) = validation else { return }
        let finish: (BookClass?) -> Void = { if $0 != nil { dismiss() } }
        if savesStartPage {
            library.setStartPage(amount, for: stored, completion: finish)
        } else {
            library.addReadingEntry(
                for: stored, pagesRead: amount, note: note.trimmed.isEmpty ? nil : note.trimmed, isQuote: isQuote,
                date: date, completion: finish
            )
        }
    }
}

/// Not metni ve türü; okuma girişi, not ekleme ve düzeltme ekranlarında ortaktır
private struct NoteFields: View {
    @Binding var note: String
    @Binding var isQuote: Bool
    var title = "Not"

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .accessibilityHidden(true)
            TextField("", text: $note, axis: .vertical)
                .lineLimit(2...8)
                .accessibilityLabel(title)
                .accessibilityIdentifier("note-field")
                .cardStyle()
                .onChange(of: note) { note = String(note.prefix(5_000)) }
            if !note.trimmed.isEmpty {
                Toggle("Kitaptan alıntı", isOn: $isQuote)
                    .font(.subheadline)
                    .accessibilityIdentifier("quote-toggle")
            }
        }
    }
}

/// Sayfa ilerletmeden not ya da alıntı ekler
struct NoteSheet: View {
    let book: BookClass

    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var isQuote = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    NoteFields(note: $note, isQuote: $isQuote)
                    ActionErrorText()
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle("Not ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        library.addNote(note.trimmed, isQuote: isQuote, to: book) { if $0 != nil { dismiss() } }
                    }
                    .disabled(note.trimmed.isEmpty || library.isBusy(book.id))
                    .accessibilityIdentifier("save-note")
                }
            }
            .discardGuard(hasChanges: !note.trimmed.isEmpty)
        }
        .presentationDetents([.medium, .large])
    }
}

/// Günlükteki bir girişin miktarını, tarihini ve notunu düzeltir
struct EditEntrySheet: View {
    let book: BookClass
    let entry: ReadingEntry

    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var amount: String
    @State private var date: Date
    @State private var note: String
    @State private var isQuote: Bool

    init(book: BookClass, entry: ReadingEntry) {
        self.book = book
        self.entry = entry
        _amount = State(initialValue: String(entry.pagesRead))
        _date = State(initialValue: entry.date)
        _note = State(initialValue: entry.note ?? "")
        _isQuote = State(initialValue: entry.isQuote == true)
    }

    private var unitName: String { (entry.unit ?? .pages).name }

    /// Kitabın kalan kısmını aşmayan en büyük değer; bitmiş kitapta uzunluğun kendisi
    private var limit: Int {
        guard let total = book.totalAmount, total > 0 else { return 99_999 }
        return book.readingStatus == .read ? total : max(total - (book.currentPage ?? 0) + entry.pagesRead, entry.pagesRead)
    }

    private var edited: ReadingEntry? {
        guard let value = Int(amount.trimmed), (0...limit).contains(value), value > 0 || !note.trimmed.isEmpty else { return nil }
        var copy = entry
        copy.pagesRead = value
        copy.date = date
        copy.note = note.trimmed.isEmpty ? nil : note.trimmed
        copy.isQuote = isQuote && copy.note != nil ? true : nil
        return copy
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        LabeledContent(unitName.capitalized(with: Constants.locale)) {
                            TextField("0", text: $amount)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .accessibilityIdentifier("edit-amount")
                        }
                        DatePicker("Tarih", selection: $date, in: ...Date(), displayedComponents: .date)
                    } footer: {
                        if edited == nil {
                            Text("0 ile \(limit) arasında bir değer gir; miktar 0 ise not yazmalısın.").foregroundStyle(Theme.destructive)
                        }
                    }
                    Section("Not") {
                        TextField("Not", text: $note, axis: .vertical).lineLimit(2...8)
                        Toggle("Kitaptan alıntı", isOn: $isQuote).disabled(note.trimmed.isEmpty)
                    }
                    ActionErrorText()
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Girişi düzelt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        guard let edited else { return }
                        library.updateReadingEntry(edited, in: book) { if $0 != nil { dismiss() } }
                    }
                    .disabled(edited == nil || library.isBusy(book.id))
                    .accessibilityIdentifier("save-edited-entry")
                }
            }
            .discardGuard(hasChanges: note.trimmed != entry.note ?? "")
        }
    }
}

/// Başlama ve bitiş tarihini sorar; kitabı "Okundu"ya taşır ya da okunmuş kitabın tarihlerini düzeltir
struct FinishBookSheet: View {
    let book: BookClass
    var isEditingDates = false

    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    @State private var isDateUnknown = false
    @State private var started = Date()
    @State private var hasStarted = false

    private var startedDate: Date? { hasStarted ? started : nil }
    private var isOrderValid: Bool {
        isDateUnknown || !hasStarted || Calendar.current.startOfDay(for: started) <= date
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("“\(book.title)” kitabını ne zaman bitirdin?")
                        .font(.headline)
                    if !isDateUnknown {
                        DatePicker("Bitiş tarihi", selection: $date, in: ...Date(), displayedComponents: .date)
                            .datePickerStyle(.graphical)
                            .tint(Theme.calendarSelection)
                            .cardStyle(padding: 8)
                    }
                    Toggle("Tarihi hatırlamıyorum", isOn: $isDateUnknown)
                        .accessibilityIdentifier("unknown-date")
                    if isDateUnknown {
                        Text("Kitap okunanlara eklenir ama yıllık hedefine sayılmaz.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Toggle("Başlama tarihi ekle", isOn: $hasStarted)
                    if hasStarted {
                        DatePicker("Başlama tarihi", selection: $started, in: ...Date(), displayedComponents: .date)
                    }
                    if !isOrderValid {
                        Text("Başlama tarihi bitişten sonra olamaz.").font(.subheadline).foregroundStyle(Theme.destructive)
                    }
                    ActionErrorText()
                    Button(isEditingDates ? "Kaydet" : "Okundu olarak kaydet", action: save)
                        .buttonStyle(FilledButtonStyle())
                        .disabled(library.isBusy(book.id) || !isOrderValid)
                        .accessibilityIdentifier("save-finish")
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle(isEditingDates ? "Okuma tarihleri" : "Kitabı bitir")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
            }
        }
        .presentationDetents([.large])
        .onAppear {
            started = book.startedReadingDate ?? Date()
            hasStarted = book.startedReadingDate != nil
            guard isEditingDates else { return }
            date = book.readDate ?? Date()
            isDateUnknown = book.readDate == nil
        }
    }

    private func save() {
        let finished = isDateUnknown ? nil : date
        if isEditingDates {
            library.update(book, .dates(started: startedDate, finished: finished))
            dismiss()
        } else {
            library.markAsRead(library.storedVersion(of: book), started: startedDate, readDate: finished) { updated in
                if updated != nil { dismiss() }
            }
        }
    }
}

/// Açık ekranın arkasında kalacak hata bildirimini ekranın içinde gösterir
struct ActionErrorText: View {
    @EnvironmentObject private var library: LibraryViewModel

    var body: some View {
        if let message = library.actionErrorMessage {
            Text(message).font(.subheadline).foregroundStyle(Theme.destructive)
        }
    }
}

private struct TotalEditor: ViewModifier {
    @Binding var isPresented: Bool
    let book: BookClass

    @EnvironmentObject private var library: LibraryViewModel
    @State private var text = ""

    func body(content: Content) -> some View {
        let isAudio = book.readingUnit == .minutes
        content
            .onChange(of: isPresented) { if isPresented { text = book.totalAmount.map(String.init) ?? "" } }
            .alert(isAudio ? "Kaç dakika?" : "Kaç sayfa?", isPresented: $isPresented) {
                TextField(isAudio ? "Toplam dakika" : "Sayfa sayısı", text: $text)
                    .keyboardType(.numberPad)
                    .accessibilityIdentifier("total-field")
                Button("Kaydet") {
                    let value = Int(text.trimmed) ?? 0
                    if isAudio {
                        library.updateDuration(for: book, minutes: value)
                    } else {
                        library.updatePageCount(for: book, pageCount: value)
                    }
                }
                Button("Vazgeç", role: .cancel) {}
            } message: {
                Text(isAudio ? "Sesli kitabın toplam süresini dakika olarak gir." : "Elindeki baskının sayfa sayısını gir; ilerlemen buna göre hesaplanır.")
            }
    }
}

extension View {
    /// Kitabın toplam sayfasını ya da süresini soran pencere
    func totalEditor(isPresented: Binding<Bool>, book: BookClass) -> some View {
        modifier(TotalEditor(isPresented: isPresented, book: book))
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

struct ReviewSheet: View {
    let book: BookClass

    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @FocusState private var isFocused: Bool

    /// `draft`: kaydedilemeyen önceki deneme
    init(book: BookClass, draft: String?) {
        self.book = book
        _text = State(initialValue: draft ?? book.userReview ?? "")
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
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Kaydet") {
                            // Çevrimdışıyken yanıt bağlantı gelene dek dönmez; beklemek ekranı kilitlerdi
                            library.updateReview(for: book, review: text)
                            dismiss()
                        }
                    }
                }
                .discardGuard(hasChanges: text != book.userReview ?? "") { library.unsavedReviews[book.id] = nil }
        }
        .onAppear { isFocused = true }
    }
}

private struct DiscardGuard: ViewModifier {
    let hasChanges: Bool
    let onDiscard: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isConfirming = false

    func body(content: Content) -> some View {
        content
            .interactiveDismissDisabled(hasChanges)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") {
                        if hasChanges { isConfirming = true } else { dismiss() }
                    }
                }
            }
            .alert("Yazdıkların silinsin mi?", isPresented: $isConfirming) {
                Button("Sil", role: .destructive) {
                    onDiscard()
                    dismiss()
                }
                Button("Yazmaya devam et", role: .cancel) {}
            }
    }
}

extension View {
    /// "Vazgeç" düğmesini ekler; yazılan metin varken ekranın sorulmadan kapanmasını önler
    func discardGuard(hasChanges: Bool, onDiscard: @escaping () -> Void = {}) -> some View {
        modifier(DiscardGuard(hasChanges: hasChanges, onDiscard: onDiscard))
    }
}
