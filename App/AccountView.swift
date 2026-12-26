import SwiftUI

struct AccountView: View {
    private enum FormMode: Equatable { case login, register, forgot, reset }
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var identifier = ""
    @State private var username = ""
    @State private var password = ""
    @State private var resetToken = ""
    @State private var totpCode = ""
    @State private var turnstileToken: String?
    @State private var needsTwoFactor = false
    @State private var challengeVersion = 0
    @State private var mode: FormMode = .login
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                Image(systemName: api.user == nil ? "person.crop.circle.badge.questionmark" : "person.crop.circle.fill")
                    .font(.system(size: 62)).foregroundStyle(MWTheme.purple).padding(.top, 35)
                if let user = api.user {
                    if let banner = user.bannerUrl, let url = api.url(banner) {
                        AsyncImage(url: url) { phase in
                            if case .success(let image) = phase { image.resizable().scaledToFill() } else { MWTheme.surface }
                        }.frame(height: 115).clipped().clipShape(RoundedRectangle(cornerRadius: 18))
                    }
                    if let avatar = user.avatarUrl {
                        CoverView(path: avatar, width: 86).clipShape(Circle())
                    }
                    Text(user.displayName ?? user.username ?? "Manhwelia okuyucusu").font(.title2.bold())
                    Text("@\(user.username ?? "okuyucu")").foregroundStyle(MWTheme.muted)
                    Button(role: .destructive) { Task { await api.logout() } } label: { Label("Oturumu kapat", systemImage: "rectangle.portrait.and.arrow.right") }
                        .buttonStyle(.bordered).tint(.red)
                    NavigationLink { NotificationsView() } label: { Label("Bildirimler", systemImage: "bell.badge").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(.bordered).tint(MWTheme.purple)
                    NavigationLink { ProfileEditView() } label: { Label("Profil bilgilerini düzenle", systemImage: "person.crop.circle.badge.checkmark").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(.bordered).tint(MWTheme.purple)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(modeTitle).font(.title2.bold())
                        Text("Manhwelia hesabınla kütüphane ve okuma geçmişini eşitle.").font(.subheadline).foregroundStyle(MWTheme.muted)
                        if mode == .register {
                            TextField("Kullanıcı adı", text: $username).textInputAutocapitalization(.never).autocorrectionDisabled()
                                .padding(14).background(MWTheme.background, in: RoundedRectangle(cornerRadius: 13))
                        }
                        if mode != .reset {
                            TextField(mode == .login ? "E-posta veya kullanıcı adı" : "E-posta", text: $identifier)
                                .textInputAutocapitalization(.never).autocorrectionDisabled().textContentType(.username)
                                .padding(14).background(MWTheme.background, in: RoundedRectangle(cornerRadius: 13))
                        }
                        if mode == .reset { TextField("E-postadaki sıfırlama anahtarı", text: $resetToken).textInputAutocapitalization(.never).autocorrectionDisabled().padding(14).background(MWTheme.background, in: RoundedRectangle(cornerRadius: 13)) }
                        if mode == .login || mode == .register || mode == .reset {
                            SecureField(mode == .reset ? "Yeni şifre" : "Şifre", text: $password).textContentType(mode == .reset ? .newPassword : .password)
                                .padding(14).background(MWTheme.background, in: RoundedRectangle(cornerRadius: 13))
                        }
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
                                    switch mode {
                                    case .login:
                                        let signedIn = try await api.login(identifier: identifier, password: password,
                                                                          totpCode: needsTwoFactor ? totpCode : nil,
                                                                          turnstileToken: turnstileToken)
                                        if signedIn { password = ""; totpCode = "" }
                                        else { needsTwoFactor = true; turnstileToken = nil; challengeVersion += 1 }
                                    case .register:
                                        try await api.register(username: username, email: identifier, password: password, turnstileToken: turnstileToken)
                                        password = ""
                                    case .forgot:
                                        let result = try await api.forgotPassword(email: identifier, turnstileToken: turnstileToken)
                                        message = result.message ?? "E-posta kayıtlıysa sıfırlama bağlantısı gönderildi."
                                    case .reset:
                                        try await api.resetPassword(token: resetToken, password: password)
                                        password = ""; resetToken = ""; mode = .login
                                        message = "Şifre güncellendi. Yeni şifrenle giriş yapabilirsin."
                                    }
                                }
                                catch { message = error.localizedDescription }
                                busy = false
                            }
                        } label: {
                            HStack { if busy { ProgressView().tint(.white) }; Text(submitTitle) }
                                .fontWeight(.bold).frame(maxWidth: .infinity).padding(14)
                                .background(MWTheme.purple, in: RoundedRectangle(cornerRadius: 14)).foregroundStyle(.white)
                        }.disabled(busy || !formIsValid ||
                                   (api.authCapabilities?.turnstileEnabled == true && turnstileToken == nil) ||
                                   (api.authCapabilities?.turnstileEnabled == true && api.authCapabilities?.turnstileSiteKey == nil))
                        if mode == .login {
                            HStack { Button("Hesap oluştur") { mode = .register; message = nil }; Spacer(); Button("Şifremi unuttum") { mode = .forgot; message = nil } }
                                .font(.caption.bold()).tint(MWTheme.purple)
                        } else {
                            Button("Girişe dön") { mode = .login; message = nil }.font(.caption.bold()).tint(MWTheme.purple)
                            if mode == .forgot { Button("Sıfırlama anahtarını aldım") { mode = .reset; message = nil }.font(.caption.bold()).tint(MWTheme.purple) }
                        }
                    }.padding(18).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 22))
                }
                NavigationLink { SupportView() } label: {
                    Label("Destek talebi", systemImage: "questionmark.bubble")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered).tint(MWTheme.purple)
                HStack(spacing: 18) {
                    Link("Gizlilik", destination: URL(string: "https://manhwelia.com/privacy")!)
                    Link("Kullanım koşulları", destination: URL(string: "https://manhwelia.com/terms")!)
                }
                .font(.caption).tint(MWTheme.muted)
            }.padding(20)
        }
        .background(MWTheme.background.ignoresSafeArea())
        .navigationTitle("Hesap").navigationBarTitleDisplayMode(.inline)
        .task { if !api.authChecked { await api.loadSession() } }
    }

    private var modeTitle: String {
        switch mode { case .login: return "Hesabına giriş yap"; case .register: return "Hesap oluştur"; case .forgot: return "Şifre yenileme bağlantısı"; case .reset: return "Yeni şifre belirle" }
    }

    private var submitTitle: String {
        switch mode { case .login: return "Giriş yap"; case .register: return "Hesap oluştur"; case .forgot: return "Sıfırlama bağlantısı iste"; case .reset: return "Şifreyi güncelle" }
    }

    private var formIsValid: Bool {
        switch mode {
        case .login: return !identifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !password.isEmpty
        case .register:
            let user = username.trimmingCharacters(in: .whitespacesAndNewlines)
            return (3...24).contains(user.count) && user.range(of: "^[a-zA-Z0-9_.-]+$", options: .regularExpression) != nil && validEmail && validPassword
        case .forgot: return validEmail
        case .reset: return resetToken.count >= 16 && validPassword
        }
    }

    private var validEmail: Bool {
        let value = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.count <= 254 && value.range(of: "^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$", options: .regularExpression) != nil
    }

    private var validPassword: Bool {
        (8...128).contains(password.count) && password.range(of: "[A-Z]", options: .regularExpression) != nil && password.range(of: "[a-z]", options: .regularExpression) != nil && password.range(of: "[0-9]", options: .regularExpression) != nil
    }
}
