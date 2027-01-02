import AppIntents

struct AddReadingIntent: AppIntent {
    static let title: LocalizedStringResource = "Okuma ekle"
    static let description = IntentDescription("Okuduğun kitap için okuma girişini açar.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppRouter.shared.destination = .addEntry
        return .result()
    }
}

struct BookTrackerShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddReadingIntent(),
            phrases: ["\(.applicationName) ile okuma ekle", "\(.applicationName) okuma ekle"],
            shortTitle: "Okuma ekle",
            systemImageName: "book.fill"
        )
    }
}
