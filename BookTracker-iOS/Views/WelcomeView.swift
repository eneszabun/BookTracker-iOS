import AuthenticationServices
import SwiftUI

/// Giriş ekranı. Görünüm tercihinden bağımsız olarak koyu marka zemini kullanır.
struct WelcomeView: View {
    @EnvironmentObject private var session: UserSessionManager

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 28) {
                    CoverFan()
                        .padding(.top, 24)
                    Spacer(minLength: 0)
                    introduction
                    signInButtons
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Theme.brand.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Okuduğun her sayfa bir yerde dursun")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(Theme.onHero)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Kitaplarını listele, kaldığın sayfayı kaydet, yıllık hedefine ne kadar yaklaştığını gör.")
                .font(.body)
                .foregroundStyle(Theme.onHeroSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var signInButtons: some View {
        VStack(spacing: 12) {
            if let message = session.errorMessage {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(Theme.onHero)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("sign-in-error")
            }

            SignInWithAppleButton(.continue) { request in
                session.prepareAppleRequest(request)
            } onCompletion: { result in
                session.signInWithApple(result)
            }
            .signInWithAppleButtonStyle(.white)
            .frame(height: 52)
            .clipShape(RoundedRectangle(cornerRadius: Constants.UI.controlRadius, style: .continuous))

            Button {
                session.signInWithGoogle()
            } label: {
                HStack(spacing: 10) {
                    Image("GoogleLogo")
                        .resizable()
                        .frame(width: 20, height: 20)
                        .accessibilityHidden(true)
                    Text("Google ile devam et")
                }
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.onHero)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: Constants.UI.controlRadius, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("google-sign-in")

            Button("Hesap açmadan devam et", action: session.continueAsGuest)
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.onHero)
                .frame(minHeight: 44)
                .accessibilityIdentifier("guest-mode")
            Text("Hesapsız kullanımda kitapların yalnızca bu cihazda saklanır.")
                .font(.footnote)
                .foregroundStyle(Theme.onHeroSecondary)
                .multilineTextAlignment(.center)
            Link("Gizlilik politikası", destination: Constants.Web.privacy)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.onHero)
                .frame(minHeight: 44)
                .accessibilityIdentifier("privacy-policy")
        }
        .disabled(session.isWorking)
        .overlay {
            if session.isWorking {
                ProgressView().controlSize(.large).tint(Theme.onHero)
            }
        }
    }
}

private struct CoverFan: View {
    private let covers = [
        ("Aylak Adam", "Yusuf Atılgan", 4, -16.0, -96.0, 22.0),
        ("Mülksüzler", "Ursula K. Le Guin", 2, 16.0, 96.0, 22.0),
        ("Saatleri Ayarlama Enstitüsü", "Ahmet Hamdi Tanpınar", 1, 0.0, 0.0, 0.0)
    ]

    var body: some View {
        ZStack {
            ForEach(covers, id: \.0) { title, author, palette, angle, x, y in
                GeneratedCover(title: title, author: author, paletteIndex: palette, width: 138)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .shadow(color: .black.opacity(0.35), radius: 14, y: 8)
                    .rotationEffect(.degrees(angle))
                    .offset(x: x, y: y)
            }
        }
        .frame(height: 250)
        .accessibilityHidden(true)
    }
}
