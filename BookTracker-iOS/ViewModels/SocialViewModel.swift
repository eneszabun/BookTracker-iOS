import Foundation

/// Profil, arkadaş listesi ve istekler; bütün ekranlar aynı örneği paylaşır
final class SocialViewModel: ObservableObject {
    struct Person: Identifiable, Hashable {
        let uid: String
        let friendship: Friendship
        let profile: UserProfile?

        var id: String { uid }
        var name: String { profile?.displayName ?? "Kullanıcı" }
    }

    enum Relation: Equatable {
        case none
        case myself
        case requested
        case incoming
        case friend
        case blocked
    }

    enum SearchState: Equatable {
        case idle
        case searching
        case notFound
        case failed(String)
        case found(UserProfile)
    }

    @Published private(set) var profile: UserProfile?
    @Published private(set) var isLoading = true
    @Published private(set) var friends: [Person] = []
    @Published private(set) var incoming: [Person] = []
    @Published private(set) var outgoing: [Person] = []
    @Published private(set) var blocked: [Person] = []
    @Published private(set) var buddyReads: [BuddyRead] = []
    /// Kütüphane özeti sunucuya gönderilemedi; kendiliğinden yeniden denenir
    @Published private(set) var publishFailed = false
    @Published private(set) var isSavingProfile = false
    @Published private(set) var searchState: SearchState = .idle
    @Published var errorMessage: String?
    @Published var profileErrorMessage: String?
    @Published var actionErrorMessage: String?

    private let service: SocialService
    private let publishDelay: TimeInterval
    private var observations: [LibraryObservation] = []
    private var friendships: [Friendship] = []
    private var profiles: [String: UserProfile] = [:]
    private var hasLoadedProfile = false
    private var hasLoadedFriendships = false
    private var library: SharedLibrary?
    private var publishedLibrary: SharedLibrary?
    private var pendingPublish: DispatchWorkItem?
    private var publishAttempts = 0
    private let retryDelay: TimeInterval
    private var allBuddyReads: [BuddyRead] = []
    private var ownBooks: [BookClass] = []
    private var sentProgress: [String: Int] = [:]
    private var searchToken = UUID()
    private var searchedText: String?

    init(service: SocialService = AppServices.shared.social, publishDelay: TimeInterval = 1.5, retryDelay: TimeInterval = 10) {
        self.service = service
        self.publishDelay = publishDelay
        self.retryDelay = retryDelay
    }

    // MARK: - Yükleme

    func start() {
        guard observations.isEmpty else { return }
        reload()
    }

    func reload() {
        observations = []
        hasLoadedProfile = false
        hasLoadedFriendships = false
        profiles = [:]
        errorMessage = nil
        isLoading = true
        observations = [
            service.observeProfile { [weak self] result in
                DispatchQueue.main.async { self?.receiveProfile(result) }
            },
            service.observeFriendships { [weak self] result in
                DispatchQueue.main.async { self?.receiveFriendships(result) }
            },
            service.observeBuddyReads { [weak self] result in
                // Arkadaş listesi bu bölüm olmadan da kullanılabilir
                guard case .success(let reads) = result else { return }
                DispatchQueue.main.async {
                    self?.allBuddyReads = reads
                    self?.refreshBuddyReads()
                }
            }
        ]
    }

    private func receiveProfile(_ result: Result<UserProfile?, Error>) {
        switch result {
        case .success(let profile):
            let wasSharing = self.profile?.sharesLibrary ?? false
            self.profile = profile
            hasLoadedProfile = true
            // Paylaşım kapatılınca sunucudaki özet silinir; yeniden açılınca baştan yayımlanmalı
            if profile?.sharesLibrary != true { publishedLibrary = nil }
            if profile?.sharesLibrary == true, !wasSharing { schedulePublish() }
            finishLoadingIfReady()
        case .failure(let error):
            fail(with: error)
        }
    }

    private func receiveFriendships(_ result: Result<[Friendship], Error>) {
        switch result {
        case .success(let friendships):
            self.friendships = friendships
            hasLoadedFriendships = true
            rebuildPeople()
            fetchMissingProfiles()
            finishLoadingIfReady()
        case .failure(let error):
            fail(with: error)
        }
    }

    private func finishLoadingIfReady() {
        if hasLoadedProfile, hasLoadedFriendships { isLoading = false }
    }

    private func fail(with error: Error) {
        errorMessage = error.userFacingMessage
        isLoading = false
    }

    private func fetchMissingProfiles() {
        guard let me = service.currentUserId else { return }
        for uid in friendships.compactMap({ $0.otherMember(than: me) }) where profiles[uid] == nil {
            service.fetchProfile(of: uid) { [weak self] result in
                DispatchQueue.main.async {
                    guard let self, case .success(let profile?) = result else { return }
                    self.profiles[uid] = profile
                    self.rebuildPeople()
                }
            }
        }
    }

    private func rebuildPeople() {
        guard let me = service.currentUserId else { return }
        func people(where condition: (Friendship) -> Bool) -> [Person] {
            friendships.filter(condition)
                .compactMap { friendship in
                    friendship.otherMember(than: me).map { Person(uid: $0, friendship: friendship, profile: profiles[$0]) }
                }
                .sorted { $0.name.compare($1.name, options: .caseInsensitive, locale: Constants.locale) == .orderedAscending }
        }
        friends = people { $0.status == .accepted }
        incoming = people { $0.status == .pending && $0.requestedBy != me }
        outgoing = people { $0.status == .pending && $0.requestedBy == me }
        blocked = people { $0.status == .blocked && $0.blockedBy == me }
        refreshBuddyReads()
    }

    // MARK: - Profil

    func saveProfile(username: String, displayName: String, photoURL: URL?, sharesLibrary: Bool, completion: @escaping (Bool) -> Void = { _ in }) {
        guard !isSavingProfile else { return }
        let username = Username.normalized(username)
        let displayName = String(displayName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(50))
        guard Username.isValid(username) else {
            profileErrorMessage = SocialServiceError.invalidUsername.userFacingMessage
            completion(false)
            return
        }
        guard !displayName.isEmpty else {
            profileErrorMessage = "Arkadaşlarının göreceği adı yaz."
            completion(false)
            return
        }

        guard Username.isAllowedName(username), Username.isAllowedName(displayName) else {
            profileErrorMessage = SocialServiceError.forbiddenName.userFacingMessage
            completion(false)
            return
        }

        profileErrorMessage = nil
        isSavingProfile = true
        service.saveProfile(username: username, displayName: displayName, photoURL: photoURL, sharesLibrary: sharesLibrary) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isSavingProfile = false
                switch result {
                case .success:
                    completion(true)
                case .failure(let error):
                    self.profileErrorMessage = error.userFacingMessage
                    completion(false)
                }
            }
        }
    }

    // MARK: - Arkadaş ekleme

    func relation(to uid: String) -> Relation {
        guard let me = service.currentUserId, uid != me else { return .myself }
        guard let friendship = friendships.first(where: { $0.members.contains(uid) }) else { return .none }
        switch friendship.status {
        case .accepted: return .friend
        case .pending: return friendship.requestedBy == me ? .requested : .incoming
        case .blocked: return friendship.blockedBy == me ? .blocked : .none
        case .declined: return .none
        }
    }

    func search(_ text: String) {
        let username = Username.normalized(text)
        let token = UUID()
        searchToken = token
        searchedText = text
        guard Username.isValid(username) else {
            searchState = .failed(SocialServiceError.invalidUsername.userFacingMessage)
            return
        }
        searchState = .searching
        service.findProfile(username: username) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.searchToken == token else { return }
                switch result {
                case .success(let profile?):
                    self.profiles[profile.uid] = profile
                    self.searchState = .found(profile)
                case .success(nil):
                    self.searchState = .notFound
                case .failure(let error):
                    self.searchState = .failed(error.userFacingMessage)
                }
            }
        }
    }

    /// Metin değişikliği bildirimi aramadan sonra gelebilir; aranan metnin kendisi sonucu silmez
    func searchTextChanged(to text: String) {
        if text != searchedText { resetSearch() }
    }

    func resetSearch() {
        searchToken = UUID()
        searchedText = nil
        searchState = .idle
    }

    func sendRequest(to uid: String) {
        actionErrorMessage = nil
        // Karşı taraf zaten istek gönderdiyse ikinci istek yerine onunki kabul edilir
        if let request = incoming.first(where: { $0.uid == uid }) {
            accept(request)
            return
        }
        service.sendRequest(to: uid) { [weak self] result in
            if case .success = result { Telemetry.log(.friendRequestSent) }
            self?.reportFailure(of: result.mapError { $0.isPermissionDenied ? SocialServiceError.requestRejected : $0 })
        }
    }

    func accept(_ person: Person) {
        actionErrorMessage = nil
        service.accept(person.friendship) { [weak self] in self?.reportFailure(of: $0) }
    }

    func decline(_ person: Person) {
        actionErrorMessage = nil
        service.decline(person.friendship) { [weak self] in self?.reportFailure(of: $0) }
    }

    func report(_ uid: String, profile: UserProfile?, reason: Friendship.ReportReason, completion: @escaping (Bool) -> Void) {
        actionErrorMessage = nil
        service.report(uid, profile: profile, reason: reason) { [weak self] result in
            self?.reportFailure(of: result)
            DispatchQueue.main.async {
                if case .success = result { completion(true) } else { completion(false) }
            }
        }
    }

    func remove(_ person: Person) {
        actionErrorMessage = nil
        endBuddyReads(with: person) { [weak self] in
            self?.service.remove(person.friendship) { self?.reportFailure(of: $0) }
        }
    }

    func block(_ person: Person) {
        actionErrorMessage = nil
        endBuddyReads(with: person) { [weak self] in
            self?.service.block(person.friendship) { self?.reportFailure(of: $0) }
        }
    }

    private func reportFailure(of result: Result<Void, Error>) {
        guard case .failure(let error) = result else { return }
        DispatchQueue.main.async { self.actionErrorMessage = error.userFacingMessage }
    }

    // MARK: - Kütüphane paylaşımı

    /// Listeler değiştikçe çağrılır; art arda gelen değişiklikler tek yazmada birleşir
    func libraryDidChange(_ library: SharedLibrary) {
        self.library = library
        schedulePublish()
    }

    private func schedulePublish() {
        pendingPublish?.cancel()
        guard profile?.sharesLibrary == true, let library, library != publishedLibrary else { return }
        let work = DispatchWorkItem { [weak self] in self?.publish(library) }
        pendingPublish = work
        DispatchQueue.main.asyncAfter(deadline: .now() + publishDelay, execute: work)
    }

    private func publish(_ library: SharedLibrary) {
        guard profile?.sharesLibrary == true else { return }
        publishedLibrary = library
        service.publish(library) { [weak self] result in
            DispatchQueue.main.async { self?.didPublish(result) }
        }
    }

    private func didPublish(_ result: Result<Void, Error>) {
        if case .success = result {
            publishAttempts = 0
            publishFailed = false
            return
        }
        publishedLibrary = nil
        publishFailed = true
        publishAttempts += 1
        // 10 sn, 20 sn, 40 sn… en çok 10 dakika
        let delay = min(retryDelay * pow(2, Double(publishAttempts - 1)), 600)
        pendingPublish?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.schedulePublish() }
        pendingPublish = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    func retryPublish() {
        publishAttempts = 0
        schedulePublish()
    }

    // MARK: - Birlikte okuma

    var currentUserId: String { service.currentUserId ?? "" }

    func friend(in read: BuddyRead) -> Person? {
        read.friend(of: currentUserId).flatMap { uid in friends.first { $0.uid == uid } }
    }

    func buddyRead(for book: BookClass) -> BuddyRead? {
        buddyReads.first { $0.book.id == book.id || $0.book.book.isSameWork(as: book) }
    }

    /// Arkadaşlığı bitmiş kişilerle olan kayıtlar gösterilmez
    private func refreshBuddyReads() {
        buddyReads = allBuddyReads.filter { friend(in: $0) != nil }
        syncBuddyProgress()
    }

    func startBuddyRead(_ book: BookClass, with person: Person, completion: @escaping (Bool) -> Void) {
        guard let percent = book.buddyPercent else {
            actionErrorMessage = "Birlikte okumak için önce kitabın sayfa sayısını ekle."
            completion(false)
            return
        }
        actionErrorMessage = nil
        service.startBuddyRead(with: person.uid, book: SharedBook(book), percent: percent, completion: handler(completion))
    }

    func acceptBuddyRead(_ read: BuddyRead) {
        actionErrorMessage = nil
        service.acceptBuddyRead(read, percent: ownPercent(in: read) ?? 0) { [weak self] in self?.reportFailure(of: $0) }
    }

    func endBuddyRead(_ read: BuddyRead) {
        actionErrorMessage = nil
        service.endBuddyRead(read) { [weak self] in self?.reportFailure(of: $0) }
    }

    /// Notlar yalnızca arkadaşlık sürerken silinebilir; silinemese de arkadaşlık yine sonlandırılır
    private func endBuddyReads(with person: Person, then next: @escaping () -> Void) {
        let group = DispatchGroup()
        for read in allBuddyReads where read.members.contains(person.uid) {
            group.enter()
            service.endBuddyRead(read) { _ in group.leave() }
        }
        group.notify(queue: .main, execute: next)
    }

    func observeNotes(of read: BuddyRead, onChange: @escaping (Result<[BuddyRead.Note], Error>) -> Void) -> LibraryObservation {
        service.observeBuddyNotes(of: read) { result in DispatchQueue.main.async { onChange(result) } }
    }

    func addBuddyNote(_ text: String, to read: BuddyRead, completion: @escaping (Bool) -> Void) {
        actionErrorMessage = nil
        service.addBuddyNote(String(text.prefix(2_000)), percent: ownPercent(in: read) ?? 0, to: read, completion: handler(completion))
    }

    private func handler(_ completion: @escaping (Bool) -> Void) -> (Result<Void, Error>) -> Void {
        { [weak self] result in
            self?.reportFailure(of: result)
            DispatchQueue.main.async {
                if case .success = result { completion(true) } else { completion(false) }
            }
        }
    }

    /// Kütüphanedeki ilerleme; kitap orada yoksa daha önce paylaşılan değer
    func ownPercent(in read: BuddyRead) -> Int? {
        let shared = read.book.book
        let own = ownBooks.first { $0.id == shared.id } ?? ownBooks.first { $0.isSameWork(as: shared) }
        return own?.buddyPercent ?? read.progress[currentUserId]
    }

    func ownBooksDidChange(_ books: [BookClass]) {
        ownBooks = books
        syncBuddyProgress()
    }

    private func syncBuddyProgress() {
        for read in buddyReads where read.status == .active {
            guard let percent = ownPercent(in: read), percent != read.progress[currentUserId], sentProgress[read.id] != percent else { continue }
            sentProgress[read.id] = percent
            service.updateBuddyProgress(read, percent: percent) { [weak self] result in
                // Sonraki değişiklikte yeniden gönderilir
                guard case .failure = result else { return }
                DispatchQueue.main.async { self?.sentProgress[read.id] = nil }
            }
        }
    }
}
