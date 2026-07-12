import SwiftUI

struct CurrentlyReadingView: View {
    @StateObject private var viewModel = BookViewModel()
    @State private var showingReadingEntry = false
    @State private var selectedBook: BookClass?
    
    var body: some View {
        Group {
            if viewModel.isLoading {
                ProgressView()
                    .tint(Theme.accentColor)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.currentlyReadingBooks.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 16) {
                        ForEach(viewModel.currentlyReadingBooks) { book in
                            CurrentlyReadingCard(
                                book: book,
                                onAddProgress: {
                                    selectedBook = book
                                    showingReadingEntry = true
                                },
                                onMarkAsRead: {
                                    markAsRead(book)
                                },
                                onRemove: {
                                    removeFromCurrentlyReading(book)
                                }
                            )
                        }
                    }
                    .padding()
                }
            }
        }
        .background(Theme.backgroundColor.ignoresSafeArea())
        .navigationTitle("Şu An Okunuyor")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            viewModel.loadCurrentlyReadingBooks()
        }
        .sheet(isPresented: $showingReadingEntry) {
            if let book = selectedBook {
                ReadingEntrySheetView(
                    book: book,
                    onSave: { pagesRead, note in
                        addReadingEntry(book: book, pagesRead: pagesRead, note: note)
                        showingReadingEntry = false
                    },
                    onCancel: {
                        showingReadingEntry = false
                    }
                )
                .presentationDetents([.height(350)])
            }
        }
    }
    
    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "book.fill")
                .font(.system(size: 50))
                .foregroundColor(Theme.textTertiary)
            
            Text("Şu an okunan kitap yok")
                .font(.headline)
                .foregroundColor(Theme.textPrimary)
            
            Text("Bir kitabı \"Okunuyor\" olarak işaretleyin")
                .font(.subheadline)
                .foregroundColor(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func addReadingEntry(book: BookClass, pagesRead: Int, note: String?) {
        FirestoreService.shared.addReadingEntry(for: book, pagesRead: pagesRead, note: note) { result in
            if case .success = result {
                viewModel.loadCurrentlyReadingBooks()
            }
        }
    }
    
    private func markAsRead(_ book: BookClass) {
        FirestoreService.shared.markAsRead(book, readDate: Date()) { result in
            if case .success = result {
                viewModel.loadCurrentlyReadingBooks()
            }
        }
    }
    
    private func removeFromCurrentlyReading(_ book: BookClass) {
        FirestoreService.shared.removeFromCurrentlyReading(book.id) { result in
            if case .success = result {
                viewModel.loadCurrentlyReadingBooks()
            }
        }
    }
}

// MARK: - Okunuyor Kartı
private struct CurrentlyReadingCard: View {
    let book: BookClass
    let onAddProgress: () -> Void
    let onMarkAsRead: () -> Void
    let onRemove: () -> Void
    
    private var progress: Double {
        guard let total = book.pageCount, total > 0 else { return 0 }
        let current = book.currentPage ?? 0
        return min(Double(current) / Double(total), 1)
    }
    
    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                // Kapak
                if let url = book.displayImageURL {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                        default:
                            placeholderCover
                        }
                    }
                    .frame(width: 70, height: 100)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    placeholderCover
                        .frame(width: 70, height: 100)
                }
                
                // Detaylar
                VStack(alignment: .leading, spacing: 6) {
                    Text(book.title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(2)
                    
                    if let author = book.authors.first {
                        Text(author)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.textSecondary)
                    }
                    
                    Spacer()
                    
                    // İlerleme
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("\(book.currentPage ?? 0) / \(book.pageCount ?? 0) sayfa")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.textSecondary)
                            Spacer()
                            Text("%\(Int(progress * 100))")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(Theme.accentColor)
                        }
                        
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Theme.buttonBackground)
                                    .frame(height: 6)
                                
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Theme.accentColor)
                                    .frame(width: geo.size.width * progress, height: 6)
                            }
                        }
                        .frame(height: 6)
                    }
                }
            }
            
            // Butonlar
            HStack(spacing: 10) {
                Button {
                    onAddProgress()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 12))
                        Text("Okuma Gir")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Theme.accentColor)
                    .cornerRadius(8)
                }
                
                Button {
                    onMarkAsRead()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12))
                        Text("Bitirdim")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(Theme.accentColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Theme.accentColor.opacity(0.15))
                    .cornerRadius(8)
                }
                
                Button {
                    onRemove()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.textSecondary)
                        .padding(8)
                        .background(Theme.buttonBackground)
                        .cornerRadius(8)
                }
            }
        }
        .padding(14)
        .background(Theme.cardBackground)
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 8, y: 4)
    }
    
    private var placeholderCover: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Theme.buttonBackground)
            .overlay(
                Image(systemName: "book.closed.fill")
                    .foregroundColor(Theme.textSecondary)
            )
    }
}

// MARK: - Okuma Girişi Sheet
private struct ReadingEntrySheetView: View {
    let book: BookClass
    let onSave: (Int, String?) -> Void
    let onCancel: () -> Void
    
    @State private var pagesRead: String = ""
    @State private var note: String = ""

    private var currentPage: Int { book.currentPage ?? 0 }
    private var totalPages: Int { book.pageCount ?? 0 }

    /// Toplam sayfa biliniyorsa kalan sayfa sayısı (aşılmasını engellemek için)
    private var remainingPages: Int? {
        guard totalPages > 0 else { return nil }
        return max(0, totalPages - currentPage)
    }

    private var enteredPages: Int? {
        guard let value = Int(pagesRead), value > 0 else { return nil }
        return value
    }

    private var exceedsTotal: Bool {
        guard let remaining = remainingPages, let entered = enteredPages else { return false }
        return entered > remaining
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                // Kitap bilgisi
                VStack(spacing: 4) {
                    Text(book.title)
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)

                    Text(totalPages > 0 ? "Mevcut: \(currentPage) / \(totalPages) sayfa" : "Mevcut: \(currentPage). sayfa")
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                }

                Divider()

                // Sayfa girişi
                VStack(alignment: .leading, spacing: 8) {
                    Text("Kaç sayfa okudunuz?")
                        .font(.subheadline)
                        .foregroundColor(Theme.textSecondary)

                    TextField("Sayfa sayısı", text: $pagesRead)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)

                    if exceedsTotal, let remaining = remainingPages {
                        Text("En fazla \(remaining) sayfa girebilirsin (toplam \(totalPages) sayfa).")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
                
                // Not
                VStack(alignment: .leading, spacing: 8) {
                    Text("Not (opsiyonel)")
                        .font(.subheadline)
                        .foregroundColor(Theme.textSecondary)
                    
                    TextField("Düşünceleriniz...", text: $note)
                        .textFieldStyle(.roundedBorder)
                }
                
                Spacer()
            }
            .padding()
            .background(Theme.backgroundColor)
            .navigationTitle("Okuma Girişi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("İptal") { onCancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        if let pages = enteredPages, !exceedsTotal {
                            onSave(pages, note.isEmpty ? nil : note)
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(enteredPages == nil || exceedsTotal)
                }
            }
        }
    }
}

#Preview {
    NavigationView {
        CurrentlyReadingView()
    }
}

