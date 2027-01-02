import SwiftUI

/// Kitabın etiketlerini seçer; yeni etiket ekler
struct TagsSheet: View {
    let book: BookClass

    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var selected: [String]
    @State private var text = ""

    init(book: BookClass) {
        self.book = book
        _selected = State(initialValue: book.tags ?? [])
    }

    private var options: [String] {
        selected + library.allTags.filter { tag in !selected.contains { $0 == tag } }
    }

    var body: some View {
        NavigationStack {
            List {
                Group {
                    Section {
                        HStack {
                            TextField("Yeni etiket", text: $text)
                                .onSubmit(add)
                                .accessibilityIdentifier("tag-field")
                            Button("Ekle", action: add)
                                .disabled(text.trimmed.isEmpty || selected.count >= 20)
                                .accessibilityIdentifier("add-tag")
                        }
                    }
                    if !options.isEmpty {
                        Section("Etiketler") {
                            ForEach(options, id: \.self) { tag in
                                let isOn = selected.contains(tag)
                                Button {
                                    if isOn { selected.removeAll { $0 == tag } } else { selected.append(tag) }
                                } label: {
                                    HStack {
                                        Text(tag).foregroundStyle(Theme.textPrimary)
                                        Spacer()
                                        if isOn { Image(systemName: "checkmark").foregroundStyle(Theme.primary) }
                                    }
                                }
                                .accessibilityAddTraits(isOn ? .isSelected : [])
                            }
                        }
                    }
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Etiketler")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        add()
                        library.update(book, .tags(selected))
                        dismiss()
                    }
                    .accessibilityIdentifier("save-tags")
                }
            }
        }
    }

    private func add() {
        let tag = String(text.trimmed.prefix(40))
        text = ""
        // "Roman" ve "roman" iki ayrı etiket olmasın
        guard !tag.isEmpty, selected.count < 20,
              !selected.contains(where: { BookListFilter.normalized($0) == BookListFilter.normalized(tag) }) else { return }
        selected.append(library.allTags.first { BookListFilter.normalized($0) == BookListFilter.normalized(tag) } ?? tag)
    }
}
