import SwiftUI

struct CurrentlyReadingView: View {
    @StateObject private var viewModel = BookViewModel()
    @State private var showingReadingEntry = false
    @State private var selectedBook: BookClass?
    @State private var showFinishConfirmation = false
    @State private var pendingEntry: PendingReadingEntry?
    @State private var pendingBook: BookClass?

    var body: some View {
        Group {
            if viewModel.isLoading {
                ProgressView()
                    .tint(Theme.accentColor)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = viewModel.errorMessage, !error.isEmpty {
                ErrorStateView(
                    title: "Kitaplar yüklenemedi",
                    message: error,
                    action: { viewModel.loadCurrentlyReadingBooks() }
                )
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
                ReadingEntrySheet(
                    book: book,
                    currentPage: book.currentPage ?? 0,
                    onSave: { pagesRead, note in
                        handleAddReadingEntry(book: book, pagesRead: pagesRead, note: note)
                        showingReadingEntry = false
                    },
                    onCancel: {
                        showingReadingEntry = false
                    }
                )
                .presentationDetents([.height(350)])
            }
        }
        .confirmationDialog("Kitabı bitir", isPresented: $showFinishConfirmation, presenting: pendingEntry) { entry in
            Button("Okundu olarak işaretle") {
                if let book = pendingBook {
                    commitReadingEntry(book: book, pagesRead: entry.pagesRead, note: entry.note)
                }
                pendingEntry = nil
                pendingBook = nil
            }
            Button("İptal", role: .cancel) {
                pendingEntry = nil
                pendingBook = nil
            }
        } message: { _ in
            Text("Bu giriş kitabı bitirecek ve \"Okundu\" listesine taşıyacak.")
        }
        .alert("İşlem başarısız", isPresented: Binding(get: {
            viewModel.actionErrorMessage != nil
        }, set: { newValue in
            if !newValue { viewModel.actionErrorMessage = nil }
        })) {
            Button("Tamam", role: .cancel) { }
        } message: {
            Text(viewModel.actionErrorMessage ?? "")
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
    
    /// Okuma girişi ekle; kitabı bitirecekse önce onay ister
    private func handleAddReadingEntry(book: BookClass, pagesRead: Int, note: String?) {
        let total = book.pageCount ?? 0
        let current = book.currentPage ?? 0
        if total > 0 && (current + pagesRead) >= total {
            pendingBook = book
            pendingEntry = PendingReadingEntry(pagesRead: pagesRead, note: note)
            showFinishConfirmation = true
        } else {
            commitReadingEntry(book: book, pagesRead: pagesRead, note: note)
        }
    }

    private func commitReadingEntry(book: BookClass, pagesRead: Int, note: String?) {
        viewModel.addReadingEntry(for: book, pagesRead: pagesRead, note: note) { _ in
            viewModel.loadCurrentlyReadingBooks()
        }
    }

    private func markAsRead(_ book: BookClass) {
        viewModel.markAsRead(book, readDate: Date()) { success in
            if success { viewModel.loadCurrentlyReadingBooks() }
        }
    }

    private func removeFromCurrentlyReading(_ book: BookClass) {
        viewModel.removeFromCurrentlyReading(book.id) { success in
            if success { viewModel.loadCurrentlyReadingBooks() }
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
                                .font(Theme.caption())
                                .foregroundColor(Theme.textSecondary)
                            Spacer()
                            Text("%\(Int(progress * 100))")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(Theme.accentColor)
                        }
                        
                        ReadingProgressBarView(progress: progress, height: 6)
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
        BookCoverPlaceholder(cornerRadius: 8)
    }
}

#Preview {
    NavigationView {
        CurrentlyReadingView()
    }
}

