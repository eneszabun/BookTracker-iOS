import SwiftUI

enum BookSortOption: String, CaseIterable, Identifiable {
    case newest = "Yeni -> Eski"
    case oldest = "Eski -> Yeni"
    
    var id: String { rawValue }
}

enum BookYearFilter: String, CaseIterable, Identifiable {
    case all = "Tümü"
    case last5 = "Son 5 Yıl"
    case last10 = "Son 10 Yıl"
    
    var id: String { rawValue }
}

struct BookFilterBar: View {
    @Binding var sortOption: BookSortOption
    @Binding var yearFilter: BookYearFilter
    @Binding var selectedAuthor: String?
    @Binding var selectedCategory: String?
    
    var availableAuthors: [String]
    var availableCategories: [String]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Sıralama
            Text("Sırala")
                .font(.caption)
                .foregroundColor(Theme.textSecondary)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(BookSortOption.allCases) { option in
                        FilterChip(
                            title: option.rawValue,
                            isSelected: option == sortOption
                        ) {
                            sortOption = option
                        }
                    }
                }
            }
            
            // Yıl Filtresi
            Text("Yıl")
                .font(.caption)
                .foregroundColor(Theme.textSecondary)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(BookYearFilter.allCases) { option in
                        FilterChip(
                            title: option.rawValue,
                            isSelected: option == yearFilter
                        ) {
                            yearFilter = option
                        }
                    }
                }
            }
            
            // Yazar Filtresi
            if !availableAuthors.isEmpty {
                Text("Yazar")
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary)
                
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(
                            title: "Tümü",
                            isSelected: selectedAuthor == nil
                        ) {
                            selectedAuthor = nil
                        }
                        
                        ForEach(availableAuthors, id: \.self) { author in
                            FilterChip(
                                title: author,
                                isSelected: selectedAuthor == author
                            ) {
                                selectedAuthor = author
                            }
                        }
                    }
                }
            }
            
            // Kategori Filtresi
            if !availableCategories.isEmpty {
                Text("Kategori")
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary)
                
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(
                            title: "Tümü",
                            isSelected: selectedCategory == nil
                        ) {
                            selectedCategory = nil
                        }
                        
                        ForEach(availableCategories, id: \.self) { category in
                            FilterChip(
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
}

private struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(isSelected ? .white : Theme.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isSelected ? Theme.primaryColor : Theme.buttonBackground)
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Theme.buttonBorder, lineWidth: isSelected ? 0 : 1)
                )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    BookFilterBar(
        sortOption: .constant(.newest),
        yearFilter: .constant(.all),
        selectedAuthor: .constant(nil),
        selectedCategory: .constant(nil),
        availableAuthors: ["Orhan Pamuk", "Elif Şafak"],
        availableCategories: ["Fiction", "History"]
    )
}
