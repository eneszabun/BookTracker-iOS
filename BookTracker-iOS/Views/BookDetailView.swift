import SwiftUI

struct BookDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let book: BookClass
    var onAddRead: (() -> Bool)?
    var onAddWantToRead: (() -> Bool)?
    var openLibraryDetail: OpenLibraryWorkDetail?
    @State private var isRead: Bool
    @State private var isWantToRead: Bool
    @State private var isDescriptionExpanded: Bool = false
    @State private var detailDescription: String?
    @State private var detailSubjects: [String]?
    @State private var openLibraryCoverURL: URL?
    @State private var resolvedDetail: OpenLibraryWorkDetail?
    @State private var isLoadingDetail: Bool = false
    @State private var isShowingFullImage: Bool = false
    
    private let openLibraryService = OpenLibraryService()
    
    init(book: BookClass, onAddRead: (() -> Bool)? = nil, onAddWantToRead: (() -> Bool)? = nil, isRead: Bool = false, isWantToRead: Bool = false, openLibraryDetail: OpenLibraryWorkDetail? = nil) {
        self.book = book
        self.onAddRead = onAddRead
        self.onAddWantToRead = onAddWantToRead
        self.openLibraryDetail = openLibraryDetail
        _isRead = State(initialValue: isRead)
        _isWantToRead = State(initialValue: isWantToRead)
        _resolvedDetail = State(initialValue: openLibraryDetail)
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
                            
                            if let publisher = book.publisher, !publisher.isEmpty {
                                Text("Yayıncı: \(publisher)")
                                    .foregroundColor(Theme.textSecondary)
                                    .font(Theme.caption())
                            }
                            
                            if let subject = detailSubjects?.first, !subject.isEmpty {
                                Text("Tür: \(subject)")
                                    .foregroundColor(Theme.textSecondary)
                                    .font(Theme.caption())
                            } else if let categories = book.categories, let first = categories.first, !first.isEmpty {
                                Text("Tür: \(first)")
                                    .foregroundColor(Theme.textSecondary)
                                    .font(Theme.caption())
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    
                    let descriptionValue = detailDescription?.trimmingCharacters(in: .whitespacesAndNewlines)
                    let fallbackDescription = sanitizedDescription(book.description)
                    let resolvedDescription = (descriptionValue?.isEmpty == false ? descriptionValue : nil) ?? (fallbackDescription.isEmpty ? nil : fallbackDescription) ?? (isLoadingDetail ? "Yükleniyor..." : nil)
                    
                    if let descriptionText = resolvedDescription {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(descriptionText)
                                .font(Theme.body())
                                .foregroundColor(Theme.textPrimary)
                                .lineLimit(isDescriptionExpanded ? nil : 3)
                            
                            if !(detailDescription ?? book.description).isEmpty {
                                Button(isDescriptionExpanded ? "Daha az göster" : "Daha fazla göster...") {
                                    withAnimation { isDescriptionExpanded.toggle() }
                                }
                                .font(.caption)
                                .foregroundColor(Theme.accentColor)
                            }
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
        .onAppear {
            applyOpenLibraryDetail(resolvedDetail)
            fetchOpenLibraryDetailIfNeeded()
        }
        .fullScreenCover(isPresented: $isShowingFullImage) {
            NavigationView {
                ZStack {
                    fullImageBackdrop
                    if let url = fullImageURL {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .padding()
                                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .shadow(radius: 12)
                            case .failure:
                                placeholder
                            case .empty:
                                ProgressView()
                                    .tint(Theme.accentColor)
                            @unknown default:
                                placeholder
                            }
                        }
                    } else {
                        placeholder
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Kapat") { isShowingFullImage = false }
                            .foregroundColor(Theme.accentColor)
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
        if let url = openLibraryCoverURL ?? book.displayImageURL {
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
            .onTapGesture {
                if fullImageURL != nil {
                    isShowingFullImage = true
                }
            }
        } else {
            placeholder
        }
    }
    
    private func applyOpenLibraryDetail() {
        guard let detail = openLibraryDetail else { return }
        
        if let desc = detail.description?.text, !desc.isEmpty {
            detailDescription = sanitizedDescription(desc)
        }
        
        if let subjects = detail.subjects, !subjects.isEmpty {
            detailSubjects = subjects
        }
        
        if let coverId = detail.covers?.first {
            let urlString = "https://covers.openlibrary.org/b/id/\(coverId)-L.jpg"
            openLibraryCoverURL = URL(string: urlString)
        }
    }
    
    private func applyOpenLibraryDetail(_ detail: OpenLibraryWorkDetail?) {
        guard let detail else { return }
        resolvedDetail = detail
        if let desc = detail.description?.text, !desc.isEmpty {
            detailDescription = sanitizedDescription(desc)
        }
        if let subjects = detail.subjects, !subjects.isEmpty {
            detailSubjects = subjects
        }
        if let coverId = detail.covers?.first {
            let urlString = "https://covers.openlibrary.org/b/id/\(coverId)-L.jpg"
            openLibraryCoverURL = URL(string: urlString)
        }
    }
    
    private var fullImageURL: URL? {
        if let openURL = openLibraryCoverURL {
            return openURL
        }
        if let thumb = book.displayImageURL {
            let str = thumb.absoluteString.replacingOccurrences(of: "-M.jpg", with: "-L.jpg")
            return URL(string: str) ?? thumb
        }
        return nil
    }
    
    @ViewBuilder
    private var fullImageBackdrop: some View {
        if let url = fullImageURL {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                        .blur(radius: 30)
                        .opacity(0.35)
                        .ignoresSafeArea()
                default:
                    Theme.backgroundColor.ignoresSafeArea()
                }
            }
        } else {
            Theme.backgroundColor.ignoresSafeArea()
        }
    }
    
    private func sanitizedDescription(_ text: String) -> String {
        let separator = "-----"
        if let range = text.range(of: separator) {
            let trimmed = text[..<range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private func fetchOpenLibraryDetailIfNeeded() {
        guard resolvedDetail == nil, book.id.contains("OL") else { return }
        isLoadingDetail = true
        openLibraryService.fetchWorkDetails(workKey: book.id) { result in
            DispatchQueue.main.async {
                self.isLoadingDetail = false
                switch result {
                case .success(let detail):
                    applyOpenLibraryDetail(detail)
                case .failure:
                    break
                }
            }
        }
    }
}
