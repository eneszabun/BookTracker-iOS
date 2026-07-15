import SwiftUI

// MARK: - Ortak İlerleme Çubuğu

/// Okuma ilerlemesini gösteren yeniden kullanılabilir çubuk (BookDetail, CurrentlyReading, Dashboard ortak kullanır)
struct ReadingProgressBarView: View {
    let progress: Double
    var height: CGFloat = 8
    var fillColor: Color = Theme.accentColor
    var trackColor: Color = Theme.buttonBackground
    var animated: Bool = false

    private var clamped: Double { min(max(progress, 0), 1) }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(trackColor)
                    .frame(height: height)
                Capsule()
                    .fill(fillColor)
                    .frame(width: max(height, geo.size.width * clamped), height: height)
                    .animation(animated ? .easeOut(duration: 0.5) : nil, value: clamped)
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Okuma ilerlemesi")
        .accessibilityValue("Yüzde \(Int(clamped * 100))")
    }
}

// MARK: - Ortak Kapak Placeholder

/// Kapak görseli yokken gösterilen yer tutucu (tüm kart ve detay ekranları ortak kullanır)
struct BookCoverPlaceholder: View {
    var cornerRadius: CGFloat = 8
    var fill: Color = Theme.buttonBackground
    var iconColor: Color = Theme.textSecondary
    var iconFont: Font = .title3

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(fill)
            .overlay(
                Image(systemName: "book.closed.fill")
                    .font(iconFont)
                    .foregroundColor(iconColor)
            )
    }
}

// MARK: - Ortak Okuma Girişi Sheet

/// Okuma günlüğüne sayfa girişi eklemek için ortak sheet (BookDetailView + CurrentlyReadingView)
struct ReadingEntrySheet: View {
    let book: BookClass
    let currentPage: Int
    let onSave: (Int, String?) -> Void
    let onCancel: () -> Void

    @State private var pagesRead: String = ""
    @State private var note: String = ""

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
                // Mevcut durum
                VStack(spacing: 4) {
                    Text(book.title)
                        .font(Theme.headline())
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)

                    Text(totalPages > 0 ? "Mevcut: \(currentPage) / \(totalPages) sayfa" : "Mevcut: \(currentPage). sayfa")
                        .font(Theme.caption())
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
                            .font(Theme.caption())
                            .foregroundColor(Theme.destructiveColor)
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
