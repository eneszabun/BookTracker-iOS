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
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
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
            
            Text("Filtrele")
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
    BookFilterBar(sortOption: .constant(.newest), yearFilter: .constant(.all))
}
