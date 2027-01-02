import SwiftUI

/// Kitabın diğer baskılarının kapakları arasından seçim
struct CoverPickerSheet: View {
    @ObservedObject var detail: BookDetailViewModel
    let current: URL?
    let onSelect: (ImageLinks) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 16, alignment: .top)], spacing: 20) {
                        ForEach(Array(detail.coverOptions.enumerated()), id: \.element.displayImageURL) { index, edition in
                            option(edition, index: index)
                        }
                    }
                    if detail.isLoadingCovers {
                        ProgressView("Kapaklar yükleniyor").frame(maxWidth: .infinity, minHeight: 80)
                    } else if detail.coversFailed {
                        MessageState(title: "Kapaklar yüklenemedi", message: "Bağlantını kontrol edip tekrar dene.", systemImage: "wifi.exclamationmark", actionTitle: "Tekrar dene", action: detail.loadCovers)
                    } else if !detail.coverOptions.contains(where: { $0.displayImageURL != current }) {
                        MessageState(title: "Başka kapak yok", message: "Bu kitabın farklı kapaklı bir baskısı bulunamadı.", systemImage: "book.closed")
                    }
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle("Kapak seç")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
            }
        }
        .onAppear(perform: detail.loadCovers)
    }

    private func option(_ edition: BookClass, index: Int) -> some View {
        let isSelected = edition.displayImageURL == current
        let source = [edition.publisher, edition.publishedYear.map(String.init)].compactMap { $0 }.joined(separator: ", ")
        return Button {
            if let links = edition.imageLinks { onSelect(links) }
            dismiss()
        } label: {
            VStack(spacing: 8) {
                BookCover(book: edition, width: 96)
                    .overlay {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(Theme.primary, lineWidth: 3)
                        }
                    }
                Text(source)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Kapak \(index + 1)" + (source.isEmpty ? "" : ", \(source)"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("cover-\(index)")
    }
}
