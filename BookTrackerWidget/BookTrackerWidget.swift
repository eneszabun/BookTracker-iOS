import SwiftUI
import WidgetKit

@main
struct BookTrackerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BookTrackerWidget", provider: Provider()) { WidgetView(snapshot: $0.snapshot) }
            .configurationDisplayName("Okuduğum kitap")
            .description("Kitabındaki yerini, serini ve yıllık hedefini gösterir.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct Entry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

private struct Provider: TimelineProvider {
    private static let sample = WidgetSnapshot(
        bookTitle: "Saatleri Ayarlama Enstitüsü", bookAuthor: "Ahmet Hamdi Tanpınar", progress: 0.36, progressText: "142 / 391 sayfa",
        goalText: "5 / 12 kitap", goalProgress: 0.42, streak: 4, pagesToday: 27, hasReadToday: true, date: Date()
    )

    func placeholder(in context: Context) -> Entry { Entry(date: Date(), snapshot: Self.sample) }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: Date(), snapshot: context.isPreview ? Self.sample : WidgetSnapshot.load()?.asOf(Date())))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let now = Date()
        let snapshot = WidgetSnapshot.load()
        let today = Calendar.current.startOfDay(for: now)
        let midnights = (1...2).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
        completion(Timeline(entries: ([now] + midnights).map { Entry(date: $0, snapshot: snapshot?.asOf($0)) }, policy: .atEnd))
    }
}

private struct WidgetView: View {
    let snapshot: WidgetSnapshot?

    @Environment(\.widgetFamily) private var family

    private var url: URL? { URL(string: snapshot?.bookTitle == nil ? "booktracker://bugun" : "booktracker://okuma-ekle") }

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular
            default: home
            }
        }
        .containerBackground(Theme.card, for: .widget)
        .widgetURL(url)
    }

    private var circular: some View {
        Gauge(value: snapshot?.progress ?? 0) {
            Image(systemName: "book.fill")
        } currentValueLabel: {
            Text("%\(Int((snapshot?.progress ?? 0) * 100))")
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .accessibilityLabel(snapshot?.bookTitle ?? "Okunan kitap yok")
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(snapshot?.bookTitle ?? "Okunan kitap yok").font(.headline).lineLimit(1)
            Text(snapshot?.progressText ?? "Bir kitaba başla").font(.caption)
            ProgressView(value: snapshot?.progress ?? 0)
        }
    }

    private var home: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let snapshot {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill").foregroundStyle(Theme.reading)
                    Text("\(snapshot.streak) gün").foregroundStyle(Theme.textSecondary)
                    Spacer(minLength: 0)
                    if family == .systemMedium {
                        Text(snapshot.goalText).foregroundStyle(Theme.textSecondary)
                    }
                }
                .font(.caption.weight(.semibold))
                Spacer(minLength: 0)
                Text(snapshot.bookTitle ?? "Sıradaki kitabını seç")
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(family == .systemMedium ? 2 : 3)
                    .minimumScaleFactor(0.8)
                if family == .systemMedium, let author = snapshot.bookAuthor {
                    Text(author).font(.subheadline).foregroundStyle(Theme.textSecondary).lineLimit(1)
                }
                if let progress = snapshot.progress { ProgressView(value: progress).tint(Theme.primary) }
                Text([snapshot.progressText, family == .systemMedium ? today(snapshot) : nil].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            } else {
                Image(systemName: "book.fill").font(.title2).foregroundStyle(Theme.primary)
                Spacer(minLength: 0)
                Text("Kitaplarını görmek için uygulamayı aç").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func today(_ snapshot: WidgetSnapshot) -> String {
        if snapshot.pagesToday > 0 { return "bugün \(snapshot.pagesToday) sayfa" }
        return snapshot.hasReadToday ? "bugün okudun" : "bugün henüz okumadın"
    }
}
