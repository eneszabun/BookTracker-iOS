import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var sessionManager: UserSessionManager
    @StateObject private var viewModel = ProfileViewModel()
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Profil Resmi
                if let imageURL = viewModel.profileImageURL {
                    AsyncImage(url: imageURL) { image in
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(width: 100, height: 100)
                            .clipShape(Circle())
                    } placeholder: {
                        Circle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(width: 100, height: 100)
                            .overlay(
                                Image(systemName: "person.fill")
                                    .font(.title)
                                    .foregroundColor(.gray)
                            )
                    }
                } else {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 100, height: 100)
                        .overlay(
                            Image(systemName: "person.fill")
                                .font(.title)
                                .foregroundColor(.gray)
                        )
                }
                
                // Kullanıcı Bilgileri
                VStack(spacing: 8) {
                    Text(viewModel.userName)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(Theme.textPrimary)
                    
                    Text(viewModel.email)
                        .font(.body)
                        .foregroundColor(Theme.textSecondary)
                }
                
                // İstatistikler
                HStack(spacing: 20) {
                    VStack(spacing: 4) {
                        Text("\(viewModel.booksCount)")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(Theme.buttonText)
                        Text("Kitap")
                            .font(.caption)
                            .foregroundColor(Theme.buttonText.opacity(0.7))
                    }
                    
                    Divider()
                        .background(Theme.buttonBorder)
                    
                    VStack(spacing: 4) {
                        Text("\(viewModel.wantToReadCount)")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(Theme.buttonText)
                        Text("Okunacak")
                            .font(.caption)
                            .foregroundColor(Theme.buttonText.opacity(0.7))
                    }
                }
                .padding()
                .background(Theme.buttonBackground)
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Theme.buttonBorder, lineWidth: 1)
                )
                
                Spacer()
            }
            .padding()
            .navigationTitle("Profil")
            .onAppear {
                viewModel.loadProfile()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.backgroundColor.ignoresSafeArea())
        }
        .tint(Theme.accentColor)
    }
}

#Preview {
    ProfileView()
        .environmentObject(UserSessionManager())
}
