import SwiftUI

/// Arkadaşlar sekmesindeki birlikte okuma satırı
struct BuddyReadRow: View {
    let read: BuddyRead

    @EnvironmentObject private var social: SocialViewModel
    @Environment(\.dynamicTypeSize) private var typeSize

    private var friendName: String { social.friend(in: read)?.name ?? "Arkadaşın" }

    var body: some View {
        switch read.status {
        case .active:
            NavigationLink(value: BuddyReadLink(id: read.id)) { summary.cardStyle() }
                .buttonStyle(.plain)
                .accessibilityIdentifier("buddy-\(read.id)")
        case .pending:
            VStack(alignment: .leading, spacing: 12) {
                summary
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
                layout {
                    if read.createdBy == social.currentUserId {
                        Button("Daveti geri al") { social.endBuddyRead(read) }
                            .buttonStyle(FilledButtonStyle(kind: .secondary))
                    } else {
                        Button("Katıl") { social.acceptBuddyRead(read) }
                            .buttonStyle(FilledButtonStyle())
                            .accessibilityIdentifier("join-\(read.id)")
                        Button("Reddet") { social.endBuddyRead(read) }
                            .buttonStyle(FilledButtonStyle(kind: .secondary))
                    }
                }
            }
            .cardStyle()
        }
    }

    private var summary: some View {
        HStack(spacing: 12) {
            BookCover(book: read.book.book, width: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(read.book.title).font(.headline).foregroundStyle(Theme.textPrimary)
                Text(subtitle).font(.subheadline).foregroundStyle(Theme.textSecondary)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        switch read.status {
        case .active: return "\(friendName) ile"
        case .pending: return read.createdBy == social.currentUserId ? "\(friendName) daveti henüz görmedi" : "\(friendName) birlikte okumak istiyor"
        }
    }
}

struct BuddyReadLink: Hashable {
    let id: String
}

/// İki okurun ilerlemesi ve okunan yere göre açılan notları
struct BuddyReadView: View {
    let id: String

    @EnvironmentObject private var social: SocialViewModel
    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var notes: [BuddyRead.Note] = []
    @State private var notesFailed = false
    @State private var observation: LibraryObservation?
    @State private var text = ""
    @State private var isSending = false
    @State private var isConfirmingEnd = false

    private var read: BuddyRead? { social.buddyReads.first { $0.id == id } }

    var body: some View {
        ScrollView {
            if let read {
                content(read)
                    .padding(.horizontal, Constants.UI.spacing)
                    .padding(.bottom, 24)
            } else {
                MessageState(title: "Birlikte okuma bitti", message: "Bu okuma artık yok.", systemImage: "person.2")
            }
        }
        .screenBackground()
        .navigationTitle("Birlikte okuma")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if read != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Bitir", role: .destructive) { isConfirmingEnd = true }
                        .accessibilityIdentifier("end-buddy")
                }
            }
        }
        .onAppear {
            guard let read, observation == nil else { return }
            observation = social.observeNotes(of: read) { result in
                switch result {
                case .success(let value):
                    notes = value
                    notesFailed = false
                case .failure: notesFailed = true
                }
            }
        }
        .alert("Birlikte okuma bitsin mi?", isPresented: $isConfirmingEnd) {
            Button("Bitir", role: .destructive) {
                if let read { social.endBuddyRead(read) }
                dismiss()
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Buradaki notlar ikiniz için de silinir. Kitabın ve kendi günlüğün kütüphanende kalır.")
        }
    }

    private func content(_ read: BuddyRead) -> some View {
        let own = social.ownPercent(in: read) ?? 0
        let name = social.friend(in: read)?.name ?? "Arkadaşın"
        let visible = BuddyRead.visibleNotes(notes, for: social.currentUserId, percent: own)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                BookCover(book: read.book.book, width: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(read.book.title).font(.headline).foregroundStyle(Theme.textPrimary)
                    Text(read.book.book.authorText).font(.subheadline).foregroundStyle(Theme.textSecondary)
                }
            }
            VStack(alignment: .leading, spacing: 14) {
                progress("Sen", own)
                progress(name, read.progress[read.friend(of: social.currentUserId) ?? ""] ?? 0)
                if library.savedEdition(of: read.book.book) == nil {
                    Button("Kitabı okumaya başla") { library.startReading(read.book.book) }
                        .buttonStyle(FilledButtonStyle())
                }
            }
            .cardStyle()

            SectionHeader(title: "Notlar")
            VStack(alignment: .leading, spacing: 10) {
                TextField("%\(own) noktasına not bırak", text: $text, axis: .vertical)
                    .lineLimit(1...6)
                    .accessibilityIdentifier("buddy-note")
                Button("Gönder") {
                    isSending = true
                    social.addBuddyNote(text.trimmed, to: read) { sent in
                        isSending = false
                        if sent { text = "" }
                    }
                }
                .buttonStyle(FilledButtonStyle())
                .disabled(text.trimmed.isEmpty || isSending)
                .accessibilityIdentifier("send-buddy-note")
                if let message = social.actionErrorMessage {
                    Text(message).font(.subheadline).foregroundStyle(Theme.destructive)
                }
            }
            .cardStyle()
            if notesFailed {
                Text("Notlar yüklenemedi. Bağlantını kontrol et.").font(.subheadline).foregroundStyle(Theme.destructive)
            }
            ForEach(visible.shown) { note in
                VStack(alignment: .leading, spacing: 6) {
                    Text(note.text).foregroundStyle(Theme.textPrimary)
                    Text("\(note.author == social.currentUserId ? "Sen" : name) · %\(note.percent)")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                .cardStyle()
                .accessibilityElement(children: .combine)
            }
            if let next = visible.hidden.map(\.percent).min() {
                Label("\(visible.hidden.count) not daha var. İlki kitabın %\(next) noktasında açılır.", systemImage: "lock")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityIdentifier("hidden-notes")
            }
        }
    }

    private func progress(_ name: String, _ percent: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("%\(percent)").font(.subheadline).foregroundStyle(Theme.textSecondary)
            }
            ProgressLine(progress: Double(percent) / 100)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Kitabı birlikte okumak için arkadaş seçimi
struct BuddyPickerSheet: View {
    let book: BookClass

    @EnvironmentObject private var social: SocialViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var isSending = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(social.friends) { person in
                    Button(person.name) {
                        isSending = true
                        social.startBuddyRead(book, with: person) { started in
                            isSending = false
                            if started { dismiss() }
                        }
                    }
                    .foregroundStyle(Theme.textPrimary)
                    .disabled(isSending)
                    .accessibilityIdentifier("invite-\(person.uid)")
                }
                .listRowBackground(Theme.card)
                if let message = social.actionErrorMessage {
                    Text(message).foregroundStyle(Theme.destructive).listRowBackground(Theme.card)
                }
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Kiminle okuyacaksın?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
