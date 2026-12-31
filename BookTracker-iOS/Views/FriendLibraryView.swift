import SwiftUI

struct FriendLibraryView: View {
    let person: SocialViewModel.Person

    @EnvironmentObject private var social: SocialViewModel
    @StateObject private var viewModel: FriendLibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var section: BookList = .currentlyReading
    @State private var isConfirmingRemoval = false
    @State private var isConfirmingBlock = false

    init(person: SocialViewModel.Person) {
        self.person = person
        _viewModel = StateObject(wrappedValue: FriendLibraryViewModel(uid: person.uid))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Constants.UI.spacing) {
                header
                content
            }
            .padding(.horizontal, Constants.UI.spacing)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle(person.name)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { viewModel.load() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Arkadaşlıktan çıkar", systemImage: "person.badge.minus") { isConfirmingRemoval = true }
                    Button("Engelle", systemImage: "nosign", role: .destructive) { isConfirmingBlock = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Diğer işlemler")
                .accessibilityIdentifier("friend-menu")
            }
        }
        .onAppear { viewModel.load() }
        .alert("\(person.name) arkadaşlıktan çıkarılsın mı?", isPresented: $isConfirmingRemoval) {
            Button("Çıkar", role: .destructive) {
                social.remove(person)
                dismiss()
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Birbirinizin kütüphanesini artık göremezsiniz.")
        }
        .alert("\(person.name) engellensin mi?", isPresented: $isConfirmingBlock) {
            Button("Engelle", role: .destructive) {
                social.block(person)
                dismiss()
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Kütüphaneni göremez ve sana yeni istek gönderemez.")
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            Avatar(name: person.name, url: person.profile?.photoURL, size: 84)
            Text(person.name).font(.title2.weight(.bold)).foregroundStyle(Theme.textPrimary)
            if let username = person.profile?.username {
                Text("@\(username)").font(.subheadline).foregroundStyle(Theme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var content: some View {
        if let message = viewModel.errorMessage {
            MessageState(title: "Kütüphane yüklenemedi", message: message, systemImage: "wifi.exclamationmark", actionTitle: "Tekrar dene", action: viewModel.load)
        } else if viewModel.isLoading {
            ProgressView().controlSize(.large).frame(maxWidth: .infinity, minHeight: 200)
        } else if let library = viewModel.library {
            Picker("Liste", selection: $section) {
                Text("Okunuyor").tag(BookList.currentlyReading)
                Text("Okunacak").tag(BookList.wantToRead)
                Text("Okundu").tag(BookList.read)
            }
            .pickerStyle(.segmented)
            books(in: library)
        } else {
            MessageState(title: "Kütüphane kapalı", message: "\(person.name) kütüphanesini şu an paylaşmıyor.", systemImage: "eye.slash")
        }
    }

    @ViewBuilder
    private func books(in library: SharedLibrary) -> some View {
        let books = library.books(in: section)
        if books.isEmpty {
            MessageState(title: "Bu liste boş", message: "\(person.name) buraya kitap eklediğinde görürsün.", systemImage: "books.vertical")
        } else {
            LazyVStack(alignment: .leading, spacing: 10) {
                Text("\(library.count(in: section)) kitap")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                ForEach(books) { shared in
                    NavigationLink(value: FriendBook(friendName: person.name, list: section, shared: shared)) {
                        BookRow(book: shared.friendsCopy, status: section == .currentlyReading ? .reading : nil, ratingOwner: "Puanı")
                            .cardStyle(padding: 12)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("friend-book-\(shared.id)")
                }
            }
        }
    }
}
