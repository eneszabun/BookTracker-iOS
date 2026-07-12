import SwiftUI

enum BookSortOption: String, CaseIterable, Identifiable {
    case newest = "Yeni → Eski"
    case oldest = "Eski → Yeni"
    case titleAZ = "A → Z"
    case titleZA = "Z → A"
    case ratingHigh = "Puan ↓"
    case ratingLow = "Puan ↑"
    
    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .newest, .oldest: return "calendar"
        case .titleAZ, .titleZA: return "textformat.abc"
        case .ratingHigh, .ratingLow: return "star"
        }
    }
}

enum BookYearFilter: String, CaseIterable, Identifiable {
    case all = "Tümü"
    case last5 = "Son 5 Yıl"
    case last10 = "Son 10 Yıl"
    case last20 = "Son 20 Yıl"
    
    var id: String { rawValue }
}

struct BookFilterBar: View {
    @Binding var sortOption: BookSortOption
    @Binding var yearFilter: BookYearFilter
    @Binding var selectedAuthor: String?
    @Binding var selectedCategory: String?
    
    var availableAuthors: [String]
    var availableCategories: [String]
    
    @State private var isExpanded: Bool = false
    
    /// Aktif filtre sayısı
    private var activeFilterCount: Int {
        var count = 0
        if yearFilter != .all { count += 1 }
        if selectedAuthor != nil { count += 1 }
        if selectedCategory != nil { count += 1 }
        return count
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Kompakt başlık bar
            HStack(spacing: 12) {
                // Sıralama dropdown
                Menu {
                    ForEach(BookSortOption.allCases) { option in
                        Button {
                            sortOption = option
                        } label: {
                            Label(option.rawValue, systemImage: option.icon)
                        }
                    }
                } label: {
                    CompactFilterButton(
                        icon: "arrow.up.arrow.down",
                        text: sortOption.rawValue,
                        isActive: true
                    )
                }
                
                // Filtre butonu (genişletme)
                Button {
                    withAnimation(.spring(response: 0.3)) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .font(.system(size: 14))
                        Text("Filtrele")
                            .font(.system(size: 13, weight: .medium))
                        if activeFilterCount > 0 {
                            Text("\(activeFilterCount)")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 18, height: 18)
                                .background(Theme.accentColor)
                                .clipShape(Circle())
                        }
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundColor(activeFilterCount > 0 ? Theme.accentColor : Theme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Theme.buttonBackground)
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(activeFilterCount > 0 ? Theme.accentColor.opacity(0.5) : Theme.buttonBorder, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                // Filtreleri temizle (aktif filtre varsa)
                if activeFilterCount > 0 {
                    Button {
                        withAnimation {
                            yearFilter = .all
                            selectedAuthor = nil
                            selectedCategory = nil
                        }
                    } label: {
                        Text("Temizle")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Theme.accentColor)
                    }
                }
            }
            .padding(.horizontal, 4)
            
            // Genişletilmiş filtre alanı
            if isExpanded {
                VStack(alignment: .leading, spacing: 12) {
                    Divider()
                        .padding(.vertical, 8)
                    
                    // Yıl filtresi
                    FilterRow(title: "Yayın Yılı", icon: "calendar") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(BookYearFilter.allCases) { option in
                                    CompactChip(
                                        title: option.rawValue,
                                        isSelected: option == yearFilter
                                    ) {
                                        yearFilter = option
                                    }
                                }
                            }
                        }
                    }
                    
                    // Yazar filtresi
                    if !availableAuthors.isEmpty {
                        FilterRow(title: "Yazar", icon: "person") {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    CompactChip(
                                        title: "Tümü",
                                        isSelected: selectedAuthor == nil
                                    ) {
                                        selectedAuthor = nil
                                    }
                                    
                                    ForEach(availableAuthors.prefix(10), id: \.self) { author in
                                        CompactChip(
                                            title: author,
                                            isSelected: selectedAuthor == author
                                        ) {
                                            selectedAuthor = author
                                        }
                                    }
                                }
                            }
                        }
                    }
                    
                    // Kategori filtresi
                    if !availableCategories.isEmpty {
                        FilterRow(title: "Kategori", icon: "tag") {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    CompactChip(
                                        title: "Tümü",
                                        isSelected: selectedCategory == nil
                                    ) {
                                        selectedCategory = nil
                                    }
                                    
                                    ForEach(availableCategories.prefix(10), id: \.self) { category in
                                        CompactChip(
                                            title: category,
                                            isSelected: selectedCategory == category
                                        ) {
                                            selectedCategory = category
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 4)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(Theme.cardBackground)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 4, y: 2)
    }
}

// MARK: - Alt Bileşenler

private struct CompactFilterButton: View {
    let icon: String
    let text: String
    let isActive: Bool
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 12))
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
        }
        .foregroundColor(isActive ? Theme.accentColor : Theme.textSecondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Theme.buttonBackground)
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isActive ? Theme.accentColor.opacity(0.5) : Theme.buttonBorder, lineWidth: 1)
        )
    }
}

private struct FilterRow<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: Content
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundColor(Theme.textSecondary)
            
            content
        }
    }
}

private struct CompactChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(isSelected ? .white : Theme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isSelected ? Theme.primaryColor : Theme.buttonBackground.opacity(0.8))
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isSelected ? .clear : Theme.buttonBorder.opacity(0.5), lineWidth: 0.5)
                )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    VStack {
        BookFilterBar(
            sortOption: .constant(.newest),
            yearFilter: .constant(.all),
            selectedAuthor: .constant(nil),
            selectedCategory: .constant(nil),
            availableAuthors: ["Orhan Pamuk", "Elif Şafak", "Sabahattin Ali"],
            availableCategories: ["Fiction", "History", "Science"]
        )
        .padding()
        
        Spacer()
    }
    .background(Theme.backgroundColor)
}
