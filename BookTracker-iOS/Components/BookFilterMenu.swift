import SwiftUI

/// Kütüphane ve Keşfet'in ortak sıralama/filtre menüsü
struct BookFilterMenu: View {
    @Binding var filter: BookListFilter
    let books: [BookClass]
    var defaultSortTitle = BookSortOption.relevance.rawValue

    var body: some View {
        Menu {
            Picker("Sıralama", selection: $filter.sort) {
                ForEach(BookSortOption.allCases) { option in
                    Text(option == .relevance ? defaultSortTitle : option.rawValue).tag(option)
                }
            }

            Menu("Yayın yılı") {
                Picker("Yayın yılı", selection: $filter.year) {
                    ForEach(BookYearFilter.allCases) { Text($0.rawValue).tag($0) }
                }
            }
            valueMenu("Yazar", all: "Tüm yazarlar", values: books.flatMap { $0.authors }, selection: $filter.author)
            valueMenu("Tür", all: "Tüm türler", values: books.flatMap { $0.categories ?? [] }, selection: $filter.category)

            if filter.isFiltering {
                Button("Filtreleri temizle", systemImage: "xmark", role: .destructive) { filter.clearFilters() }
            }
        } label: {
            Image(systemName: filter.isFiltering ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
        }
        .accessibilityLabel("Sırala ve filtrele")
        .accessibilityIdentifier("filter-menu")
    }

    @ViewBuilder
    private func valueMenu(_ title: String, all: String, values: [String], selection: Binding<String?>) -> some View {
        let options = BookListFilter.topValues(values)
        if !options.isEmpty {
            Menu(title) {
                Picker(title, selection: selection) {
                    Text(all).tag(String?.none)
                    ForEach(options, id: \.self) { Text($0).tag(String?.some($0)) }
                }
            }
        }
    }
}
