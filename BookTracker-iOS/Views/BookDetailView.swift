import SwiftUI

struct BookDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let book: BookClass
    var onAddRead: (() -> Bool)?
    var onAddWantToRead: (() -> Bool)?
    @State private var isRead: Bool
    @State private var isWantToRead: Bool
    @State private var isDescriptionExpanded: Bool = false
    
    init(book: BookClass, onAddRead: (() -> Bool)? = nil, onAddWantToRead: (() -> Bool)? = nil, isRead: Bool = false, isWantToRead: Bool = false) {
        self.book = book
        self.onAddRead = onAddRead
        self.onAddWantToRead = onAddWantToRead
        _isRead = State(initialValue: isRead)
        _isWantToRead = State(initialValue: isWantToRead)
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top, spacing: 14) {
                        coverView
                            .frame(width: 120, height: 180)
                            .background(Theme.buttonBackground.opacity(0.5))
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Theme.buttonBorder, lineWidth: 1)
                            )
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text(book.title)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundColor(Theme.textPrimary)
                            
                            if !book.authors.isEmpty {
                                Text(book.authors.joined(separator: ", "))
                                    .font(Theme.body())
                                    .foregroundColor(Theme.textSecondary)
                            }
                            
                            if let rating = book.averageRating {
                                HStack(spacing: 6) {
                                    Image(systemName: "star.fill")
                                        .foregroundColor(Theme.accentColor)
                                    Text(String(format: "%.1f", rating))
                                        .foregroundColor(Theme.textPrimary)
                                }
                            }
                            
                            if let formattedDate = formattedPublishedDate() {
                                Text("Yayın tarihi: \(formattedDate)")
                                    .foregroundColor(Theme.textSecondary)
                                    .font(Theme.caption())
                            }
                            if let pages = book.pageCount {
                                Text("Sayfa: \(pages)")
                                    .foregroundColor(Theme.textSecondary)
                                    .font(Theme.caption())
                            }
                            
                            if let publisher = book.publisher, !publisher.isEmpty {
                                Text("Yayıncı: \(publisher)")
                                    .foregroundColor(Theme.textSecondary)
                                    .font(Theme.caption())
                            }
                            
                            if let categories = book.categories, let first = categories.first, !first.isEmpty {
                                Text("Tür: \(first)")
                                    .foregroundColor(Theme.textSecondary)
                                    .font(Theme.caption())
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    
                    if !book.description.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(book.description)
                                .font(Theme.body())
                                .foregroundColor(Theme.textPrimary)
                                .lineLimit(isDescriptionExpanded ? nil : 3)
                            
                            Button(isDescriptionExpanded ? "Daha az göster" : "Daha fazla göster...") {
                                withAnimation { isDescriptionExpanded.toggle() }
                            }
                            .font(.caption)
                            .foregroundColor(Theme.accentColor)
                        }
                    }
                    
                    HStack(spacing: 12) {
                        if let onAddRead {
                            Button(action: {
                                let newState = onAddRead()
                                isRead = newState
                            }) {
                                VStack(spacing: 6) {
                                    Image(systemName: isRead ? "checkmark.circle.fill" : "checkmark.circle")
                                        .font(.system(size: 22, weight: .semibold))
                                    Text("Okundu")
                                        .font(.caption2)
                                }
                                .foregroundColor(isRead ? Theme.accentColor : Theme.buttonText)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Theme.buttonBackground.opacity(0.5))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(isRead ? Theme.accentColor.opacity(0.5) : Theme.buttonBorder, lineWidth: 1.2)
                                )
                            }
                            .accessibilityLabel("Okundu")
                        }
                        
                        if let onAddWantToRead {
                            Button(action: {
                                let newState = onAddWantToRead()
                                isWantToRead = newState
                            }) {
                                VStack(spacing: 6) {
                                    Image(systemName: isWantToRead ? "bookmark.fill" : "bookmark")
                                        .font(.system(size: 22, weight: .semibold))
                                    Text("Okunacak")
                                        .font(.caption2)
                                }
                                .foregroundColor(isWantToRead ? Theme.accentColor : Theme.buttonText)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Theme.buttonBackground.opacity(0.5))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(isWantToRead ? Theme.accentColor.opacity(0.5) : Theme.buttonBorder, lineWidth: 1.2)
                                )
                            }
                            .accessibilityLabel("Okumak istiyorum")
                        }
                    }
                }
                .padding()
            }
            .background(Theme.backgroundColor.ignoresSafeArea())
            .navigationTitle("Kitap Detayı")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private var placeholder: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Theme.buttonBackground.opacity(0.5))
            .overlay(
                Image(systemName: "book.closed.fill")
                    .foregroundColor(Theme.textSecondary)
                    .font(.title2)
            )
    }
    
    private func formattedPublishedDate() -> String? {
        let raw = book.publishedDate
        guard !raw.isEmpty else { return nil }
        
        let formats = ["yyyy-MM-dd", "yyyy-MM", "yyyy"]
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        
        for format in formats {
            formatter.dateFormat = format
            if let date = formatter.date(from: raw) {
                let display = DateFormatter()
                display.locale = Locale.current
                display.dateFormat = "MMMM yyyy"
                return display.string(from: date)
            }
        }
        
        return raw
    }
    
    @ViewBuilder
    private var coverView: some View {
        if let url = book.displayImageURL {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                        .clipped()
                case .failure:
                    placeholder
                case .empty:
                    ProgressView()
                        .tint(Theme.accentColor)
                @unknown default:
                    placeholder
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
        } else {
            placeholder
        }
    }
}
