import Foundation

struct UserProfile: Identifiable, Codable {
    var id: String
    var userName: String
    var email: String
    var bio: String?
    var profileImageURL: String?
    var createdAt: Date
    var updatedAt: Date
    
    enum CodingKeys: String, CodingKey {
        case id
        case userName
        case email
        case bio
        case profileImageURL
        case createdAt
        case updatedAt
    }
}
