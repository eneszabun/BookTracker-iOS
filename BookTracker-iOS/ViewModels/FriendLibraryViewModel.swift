import Foundation

final class FriendLibraryViewModel: ObservableObject {
    @Published private(set) var library: SharedLibrary?
    @Published private(set) var isLoading = true
    @Published private(set) var errorMessage: String?

    private let uid: String
    private let service: SocialService

    init(uid: String, service: SocialService = AppServices.shared.social) {
        self.uid = uid
        self.service = service
    }

    func load() {
        errorMessage = nil
        isLoading = library == nil
        service.fetchLibrary(of: uid) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isLoading = false
                switch result {
                case .success(let library):
                    self.library = library
                case .failure(let error):
                    self.library = nil
                    self.errorMessage = (error.isPermissionDenied ? SocialServiceError.libraryUnavailable : error).userFacingMessage
                }
            }
        }
    }
}
