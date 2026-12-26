import SwiftUI

struct AccountView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var identifier = ""
    @State private var password = ""
    @State private var totpCode = ""
    @State private var turnstileToken: String?
    @State private var needsTwoFactor = false
    @State private var challengeVersion = 0
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                Image(systemName: api.user == nil ? "person.crop.circle.badge.questionmark" : "person.crop.circle.fill")
                    .font(.system(size: 62)).foregroundStyle(MWTheme.purple).padding(.top, 35)
                if let user = api.user {
                    Text(user.displayName ?? user.username ?? "Manhwelia okuyucusu").font(.title2.bold())
                    Text("@\(user.username ?? "okuyucu")").foregroundStyle(MWTheme.muted)
                    Button(role: .destructive) { Task { await api.logout() } } label: { Label("Oturumu kapat", systemImage: "rectangle.portrait.and.arrow.right") }
                        .buttonStyle(.bordered).tint(.red)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Hesabına giriş yap").font(.title2.bold())
                        Text("Okuma geçmişin ve kişisel kütüphanen için Manhwelia hesabını kullan.").font(.subheadline).foregroundStyle(MWTheme.muted)
                        TextField("E-posta veya kullanıcı adı", text: $identifier)
                            .textInputAutocapitalization(.never).autocorrectionDisabled().textContentType(.username)
                            .padding(14).background(MWTheme.background, in: RoundedRectangle(cornerRadius: 13))
                        SecureField("Şifre", text: $password).textContentType(.password)
                            .padding(14).background(MWTheme.background, in: RoundedRectangle(cornerRadius: 13))
                        if needsTwoFactor {
                            TextField("Doğrulama veya kurtarma kodu", text: $totpCode)
                                .textInputAutocapitalization(.characters).autocorrectionDisabled()
                                .padding(14).background(MWTheme.background, in: RoundedRectangle(cornerRadius: 13))
                        }
                        if api.authCapabilities?.turnstileEnabled == true {
                            if let siteKey = api.authCapabilities?.turnstileSiteKey {
                                TurnstileView(siteKey: siteKey, token: $turnstileToken)
                                    .id(challengeVersion).frame(height: 70)
                            } else {
                                Text("Güvenlik doğrulaması şu anda kullanılamıyor.").font(.footnote).foregroundStyle(.orange)
                            }
                        }
                        if let message { Text(message).font(.footnote).foregroundStyle(.orange) }
                        Button {
                            Task {
                                busy = true; message = nil
                                do {
                                    let signedIn = try await api.login(identifier: identifier, password: password,
                                                                      totpCode: needsTwoFactor ? totpCode : nil,
                                                                      turnstileToken: turnstileToken)
                                    if signedIn { password = ""; totpCode = "" }
                                    else { needsTwoFactor = true; turnstileToken = nil; challengeVersion += 1 }
                                }
                                catch { message = error.localizedDescription }
                                busy = false
                            }
                        } label: {
                            HStack { if busy { ProgressView().tint(.white) }; Text("Giriş yap") }
                                .fontWeight(.bold).frame(maxWidth: .infinity).padding(14)
                                .background(MWTheme.purple, in: RoundedRectangle(cornerRadius: 14)).foregroundStyle(.white)
                        }.disabled(busy || identifier.isEmpty || password.isEmpty ||
                                   (api.authCapabilities?.turnstileEnabled == true && turnstileToken == nil) ||
                                   (api.authCapabilities?.turnstileEnabled == true && api.authCapabilities?.turnstileSiteKey == nil))
                    }.padding(18).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 22))
                }
            }.padding(20)
        }
        .background(MWTheme.background.ignoresSafeArea())
        .navigationTitle("Hesap").navigationBarTitleDisplayMode(.inline)
        .task { if !api.authChecked { await api.loadSession() } }
    }
}
