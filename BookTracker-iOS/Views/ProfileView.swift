import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var sessionManager: UserSessionManager
    @StateObject private var viewModel = ProfileViewModel()
    
    var body: some View {
        NavigationStack {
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
                    
                    Text(viewModel.email)
                        .font(.body)
                        .foregroundColor(.gray)
                }
                
                // İstatistikler
                HStack(spacing: 20) {
                    VStack(spacing: 4) {
                        Text("\(viewModel.booksCount)")
                            .font(.title2)
                            .fontWeight(.bold)
                        Text("Kitap")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    
                    Divider()
                    
                    VStack(spacing: 4) {
                        Text("\(viewModel.wantToReadCount)")
                            .font(.title2)
                            .fontWeight(.bold)
                        Text("Okunacak")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                }
                .padding()
                .background(Color.gray.opacity(0.1))
                .cornerRadius(8)
                
                Spacer()
            }
            .padding()
            .navigationTitle("Profil")
            .onAppear {
                viewModel.loadProfile()
            }
        }
    }
}

#Preview {
    ProfileView()
        .environmentObject(UserSessionManager())
}
