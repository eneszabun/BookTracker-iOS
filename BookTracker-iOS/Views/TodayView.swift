import Charts
import SwiftUI

struct TodayView: View {
    let onDiscover: () -> Void
    let onOpenLibrary: (BookList) -> Void

    @EnvironmentObject private var session: UserSessionManager
    @EnvironmentObject private var library: LibraryViewModel
    @Binding var opensEntry: Bool
    @State private var entryBook: BookClass?
    @State private var showsNotes = false

    var body: some View {
        NavigationStack {
            ScrollView {
                content
                    .padding(.bottom, 24)
            }
            .screenBackground()
            .navigationTitle(greeting)
            .navigationDestination(for: BookClass.self) { BookDetailView(book: $0) }
            .navigationDestination(for: BuddyReadLink.self) { BuddyReadView(id: $0.id) }
            .navigationDestination(isPresented: $showsNotes) { NotesView() }
        }
        .onChange(of: opensEntry && !library.isLoading, initial: true) { _, shouldOpen in
            guard shouldOpen else { return }
            opensEntry = false
            entryBook = library.currentlyReadingBooks.first
        }
        .sheet(item: $entryBook) { ReadingEntrySheet(book: $0) }
    }

    private var greeting: String {
        guard let name = session.account?.firstName else { return "Merhaba" }
        return "Merhaba, \(name)"
    }

    @ViewBuilder
    private var content: some View {
        if let message = library.errorMessage {
            MessageState(
                title: "Kitapların yüklenemedi",
                message: message,
                systemImage: "wifi.exclamationmark",
                actionTitle: "Tekrar dene",
                action: library.reload
            )
        } else if library.isLoading {
            ProgressView()
                .controlSize(.large)
                .frame(maxWidth: .infinity, minHeight: 320)
        } else {
            let stats = library.stats
            VStack(alignment: .leading, spacing: 28) {
                VStack(spacing: 12) {
                    if let current = library.currentlyReadingBooks.first {
                        CurrentBookCard(book: current) { entryBook = current }
                        ForEach(library.currentlyReadingBooks.dropFirst()) { book in
                            OtherReadingRow(book: book) { entryBook = book }
                        }
                    } else {
                        startCard
                    }
                }
                .padding(.horizontal, Constants.UI.spacing)

                VStack(spacing: 12) {
                    WeekCard(stats: stats)
                    GoalCard(stats: stats, goal: library.goal(for: stats.year))
                }
                .padding(.horizontal, Constants.UI.spacing)

                if !library.wantToReadBooks.isEmpty {
                    BookShelf(
                        title: "Sıradakiler",
                        books: Array(library.wantToReadBooks.prefix(10)),
                        actionTitle: "Tümü",
                        action: { onOpenLibrary(.wantToRead) }
                    )
                }

                if !stats.recentNotes.isEmpty {
                    NotesSection(notes: stats.recentNotes) { showsNotes = true }
                        .padding(.horizontal, Constants.UI.spacing)
                }
            }
            .padding(.top, 8)
        }
    }

    private var startCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Şu an okuduğun kitap yok")
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.onHero)
            Text(library.wantToReadBooks.isEmpty
                 ? "Bir kitap bul, okumaya başla; ilerlemen burada görünsün."
                 : "Listendeki kitaplardan birini seç ya da yeni bir tane bul.")
                .font(.body)
                .foregroundStyle(Theme.onHeroSecondary)
            Button("Kitap bul", action: onDiscover)
                .buttonStyle(FilledButtonStyle(kind: .mint))
                .padding(.top, 6)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.hero, in: RoundedRectangle(cornerRadius: Constants.UI.cornerRadius, style: .continuous))
    }
}

// MARK: - Okunan kitaplar

private struct CurrentBookCard: View {
    let book: BookClass
    let onAddEntry: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 18))

        VStack(spacing: 18) {
            NavigationLink(value: book) {
                layout {
                    BookCover(book: book, width: 104)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(book.title)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Theme.onHero)
                            .lineLimit(3)
                        Text(book.authorText)
                            .font(.subheadline)
                            .foregroundStyle(Theme.onHeroSecondary)
                            .lineLimit(2)
                        Spacer(minLength: 12)
                        if book.totalAmount ?? 0 > 0 {
                            ProgressLine(progress: book.progressFraction, tint: Theme.mint, track: .white.opacity(0.18))
                        }
                        Text(book.progressText)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.onHero)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .multilineTextAlignment(.leading)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
            }
            .buttonStyle(.plain)

            Button("Okuma ekle", systemImage: "plus", action: onAddEntry)
                .buttonStyle(FilledButtonStyle(kind: .mint))
                .accessibilityIdentifier("add-entry")
        }
        .padding(18)
        .background(Theme.hero, in: RoundedRectangle(cornerRadius: Constants.UI.cornerRadius, style: .continuous))
    }
}

private struct OtherReadingRow: View {
    let book: BookClass
    let onAddEntry: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            NavigationLink(value: book) { BookRow(book: book, status: .reading) }
                .buttonStyle(.plain)
            Button(action: onAddEntry) {
                Image(systemName: "plus")
                    .font(.body.weight(.bold))
                    .foregroundStyle(Theme.primary)
                    .frame(width: 44, height: 44)
                    .background(Theme.fill, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(book.title) için okuma ekle")
        }
        .cardStyle()
    }
}

// MARK: - Haftalık okuma

private struct WeekCard: View {
    let stats: ReadingStats

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                Text(streakText)
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            .accessibilityElement(children: .combine)
            if stats.pagesThisWeek > 0 { chart }
        }
        .cardStyle()
    }

    private var title: String {
        let amounts = [(stats.pagesThisWeek, "sayfa"), (stats.minutesThisWeek, "dakika")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }
        return amounts.isEmpty ? "Bu hafta henüz okuma yok" : "Son 7 günde " + amounts.joined(separator: ", ")
    }

    private var streakText: String {
        switch stats.streak {
        case 0: return "Bugün birkaç sayfayla başlayabilirsin."
        case 1: return "1 gündür okuyorsun."
        default: return "\(stats.streak) gündür aralıksız okuyorsun."
        }
    }

    private var chart: some View {
        Chart(stats.lastSevenDays) { day in
            BarMark(
                x: .value("Gün", Self.dayName(day.date)),
                y: .value("Sayfa", day.pages),
                width: .ratio(0.55)
            )
            .foregroundStyle(Theme.primary)
            .cornerRadius(5)
            .annotation(position: .top, spacing: 4) {
                if day.pages > 0 {
                    Text("\(day.pages)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .chartYScale(domain: 0...Double(max(stats.lastSevenDays.map { $0.pages }.max() ?? 0, 10)) * 1.15)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel().foregroundStyle(Theme.textSecondary)
            }
        }
        .frame(height: 120)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Günlere göre okunan sayfalar")
        .accessibilityValue(
            stats.lastSevenDays
                .map { "\($0.date.formatted(.dateTime.weekday(.wide).locale(Constants.locale))) \($0.pages)" }
                .joined(separator: ", ")
        )
    }

    private static func dayName(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).locale(Constants.locale))
    }
}

private struct GoalCard: View {
    let stats: ReadingStats
    let goal: ReadingGoal

    private var left: Int { goal.target - goal.done(in: stats) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(String(stats.year)) hedefi: \(goal.done(in: stats)) / \(goal.text(for: goal.target))")
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                Text(left <= 0 ? "Hedefini tamamladın." : "Hedefe \(goal.text(for: left)) kaldı.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            ProgressLine(progress: Double(goal.done(in: stats)) / Double(max(goal.target, 1)))
        }
        .cardStyle()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Notlar

private struct NotesSection: View {
    let notes: [ReadingStats.Note]
    let onShowAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Son notların", actionTitle: "Tümü", action: onShowAll)
            ForEach(notes) { NoteCard(note: $0, lineLimit: 4) }
        }
    }
}
