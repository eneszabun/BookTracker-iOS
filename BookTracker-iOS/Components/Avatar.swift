import SwiftUI

/// Profil fotoğrafı; yoksa adın baş harfleri
struct Avatar: View {
    let name: String
    let url: URL?
    let size: CGFloat

    private var initials: String {
        name.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined()
    }

    var body: some View {
        AsyncImage(url: url) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Text(initials)
                .font(.system(size: size * 0.37, weight: .bold))
                .foregroundStyle(Theme.onHero)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.brand)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}
