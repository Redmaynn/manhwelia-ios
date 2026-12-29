import SwiftUI

struct AccountView: View {
    @AppStorage("mw-accent") private var accent = "Mor"
    private enum FormMode: Equatable { case login, register }
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var identifier = ""
    @State private var username = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var totpCode = ""
    @State private var turnstileToken: String?
    @State private var needsTwoFactor = false
    @State private var challengeVersion = 0
    @State private var mode: FormMode = .login
    @State private var acceptTerms = false
    @FocusState private var editingAuth: Bool
    @State private var busy = false
    @State private var message: String?
    @State private var cacheCleared = false
    @State private var showReadingSettings = false
    @AppStorage("mw_reader_layout") private var readerLayout = "vertical"
    @AppStorage("mw_reader_direction") private var readerDirection = "rtl"
    @AppStorage("mw_reader_auto_scroll") private var readerAutoScroll = false
    @AppStorage("mw_reader_speed") private var readerSpeed = 3.0
    @AppStorage("mw_reader_bg") private var readerBackground = "dark"
    @AppStorage("mw_reader_gap") private var readerGap = 0.0
    @AppStorage("mw_reading_dim") private var readerDim = 0.0

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                if api.user == nil {
                    ZStack(alignment:.bottomLeading) {
                        Color.clear.overlay { Image("HomeArtwork").resizable().scaledToFill() }.clipped()
                        LinearGradient(colors:[.clear,MWTheme.background.opacity(0.95)],startPoint:.top,endPoint:.bottom)
                        VStack(alignment:.leading,spacing:6){Brand();Text("Hikâyene kaldığın yerden devam et").font(.subheadline.bold())}.padding(16)
                    }.frame(height:180).padding(.horizontal,-20).padding(.top,-20)
                }
                if let user = api.user {
                    if let banner = user.bannerUrl, let url = api.url(banner) {
                        RemoteArtwork(url: url).frame(height: 108).clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    if let avatar = user.avatarUrl {
                        RemoteArtwork(url: api.url(avatar)).frame(width: 86,height: 86).clipShape(Circle())
                    }
                    Text(user.displayName ?? user.username ?? "Manhwelia okuyucusu").font(.title2.bold())
                    Text("@\(user.username ?? "okuyucu")").foregroundStyle(MWTheme.muted)
                    if let role = user.role { Text(role.uppercased()).font(.caption.bold()).tracking(1).foregroundStyle(MWTheme.purple) }
                    HStack(spacing:16) {
                        Label("\(api.favoriteIDs.count) favori",systemImage:"bookmark.fill")
                        Label("\(api.localHistory().count) seri",systemImage:"book.fill")
                    }.font(.subheadline.bold()).foregroundStyle(MWTheme.muted)
                    Button(role: .destructive) { Task { await api.logout() } } label: { Label("Oturumu kapat", systemImage: "rectangle.portrait.and.arrow.right") }
                        .buttonStyle(.bordered).tint(.red)
                    NavigationLink { ProfileEditView() } label: { Label("Profil bilgilerini düzenle", systemImage: "person.crop.circle.badge.checkmark").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(.bordered).tint(MWTheme.purple)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(modeTitle).font(.title2.weight(.semibold))
                        Text("Manhwelia hesabınla yorum yap ve destek taleplerini yönet.").font(.subheadline).foregroundStyle(MWTheme.muted)
                        if mode == .register {
                            TextField("Kullanıcı adı", text: $username).textInputAutocapitalization(.never).autocorrectionDisabled()
                                .padding(14).background(MWTheme.background, in: RoundedRectangle(cornerRadius: 13))
                        }
                        HStack {
                            Image(systemName:"at").foregroundStyle(MWTheme.muted)
                            TextField(mode == .login ? "E-posta veya kullanıcı adı" : "E-posta", text: $identifier)
                                .textInputAutocapitalization(.never).autocorrectionDisabled().textContentType(.username).focused($editingAuth)
                        }.padding(12).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 10))
                        HStack {
                            Image(systemName:"lock").foregroundStyle(MWTheme.muted)
                            Group {
                                if showPassword { TextField("Şifre", text: $password) }
                                else { SecureField("Şifre", text: $password) }
                            }.textInputAutocapitalization(.never).autocorrectionDisabled()
                                .textContentType(mode == .register ? .newPassword : .password)
                            Button { showPassword.toggle() } label: { Image(systemName: showPassword ? "eye.slash" : "eye").frame(width: 32, height: 32) }
                                .accessibilityLabel(showPassword ? "Şifreyi gizle" : "Şifreyi göster")
                        }.padding(10).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 10))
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
                        if mode == .register {
                            Toggle("Kullanım koşullarını kabul ediyorum",isOn:$acceptTerms).font(.footnote)
                            Link("Kullanım koşullarını oku",destination:URL(string:"https://manhwelia.com/legal#terms")!).font(.caption)
                        }
                        if let message { Text(message).font(.footnote).foregroundStyle(.orange) }
                        Button {
                            Task {
                                busy = true; message = nil; editingAuth = false
                                defer { busy = false }
                                do {
                                    switch mode {
                                    case .login:
                                        let signedIn = try await api.login(identifier: identifier, password: password,
                                                                          totpCode: needsTwoFactor ? totpCode : nil,
                                                                          turnstileToken: turnstileToken)
                                        if signedIn { password = ""; totpCode = "" }
                                        else { needsTwoFactor = true; turnstileToken = nil; challengeVersion += 1 }
                                    case .register:
                                        try await api.register(username: username, email: identifier, password: password, acceptTerms: acceptTerms, turnstileToken: turnstileToken)
                                        password = ""
                                    }
                                }
                                catch { message = error.localizedDescription }
                            }
                        } label: {
                            HStack { if busy { ProgressView().tint(.white) }; Text(submitTitle) }
                                .fontWeight(.semibold).frame(maxWidth: .infinity).padding(12)
                                .background(MWTheme.accent, in: RoundedRectangle(cornerRadius: 10)).foregroundStyle(.white)
                        }.disabled(busy || !formIsValid ||
                                   (api.authCapabilities?.turnstileEnabled == true && turnstileToken == nil) ||
                                   (api.authCapabilities?.turnstileEnabled == true && api.authCapabilities?.turnstileSiteKey == nil))
                        if mode == .login {
                            HStack { Button("Hesap oluştur") { changeMode(.register) }; Spacer(); Link("Şifremi unuttum · Destek", destination: URL(string: "https://manhwelia.com/legal#support")!) }
                                .font(.caption.bold()).tint(MWTheme.purple)
                        } else {
                            Button("Girişe dön") { changeMode(.login) }.font(.caption.bold()).tint(MWTheme.purple)
                        }
                    }.padding(.vertical,4)
                }
                if api.canManageSpotlight {
                    NavigationLink { StudioDashboard() } label: {
                        HStack {
                            Label("Manhwelia Studio", systemImage: "sparkles.tv")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.frame(maxWidth: .infinity, minHeight: 44).padding(12).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 12)).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text("Uygulama ayarları").font(.headline)
                    Picker("Vurgu rengi",selection:$accent) {
                        ForEach(["Mor","Nane","Altın"],id:\.self) { Text($0) }
                    }.pickerStyle(.segmented)
                    Button { showReadingSettings = true } label: {
                        HStack {
                            Label("Okuma tercihleri", systemImage: "book")
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(MWTheme.muted)
                        }.frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Divider()
                    Button {
                        ArtworkCache.shared.clearPublicCache()
                        cacheCleared = true
                    } label: {
                        Label(cacheCleared ? "Görsel önbelleği temizlendi" : "Görsel önbelleğini temizle", systemImage: cacheCleared ? "checkmark.circle" : "trash")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }.buttonStyle(.plain)
                }.padding(.vertical,8)
                NavigationLink { SupportView() } label: {
                    Label("Destek talebi", systemImage: "questionmark.bubble")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered).tint(MWTheme.purple)
                HStack(spacing: 18) {
                    Link("Gizlilik", destination: URL(string: "https://manhwelia.com/legal#privacy")!)
                    Link("Kullanım koşulları", destination: URL(string: "https://manhwelia.com/legal#terms")!)
                }
                .font(.caption).tint(MWTheme.muted)
            }.padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(MWTheme.backdrop.ignoresSafeArea())
        .navigationTitle("Hesap").navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(MWTheme.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .sheet(isPresented: $showReadingSettings) {
            ReaderSettingsView(api: api, layout: $readerLayout, direction: $readerDirection, autoScroll: $readerAutoScroll,
                               speed: $readerSpeed, background: $readerBackground, gap: $readerGap, dim: $readerDim)
        }
        .task { if !api.authChecked { await api.loadSession() } }
    }

    private func changeMode(_ next: FormMode) {
        guard !busy else { return }
        withAnimation(.easeInOut(duration: 0.2)) { mode = next }
        password = ""; showPassword = false; message = nil; needsTwoFactor = false; acceptTerms = false
        totpCode = ""; turnstileToken = nil; challengeVersion += 1
    }

    private var modeTitle: String {
        mode == .login ? "Hesabına giriş yap" : "Hesap oluştur"
    }

    private var submitTitle: String {
        mode == .login ? "Giriş yap" : "Hesap oluştur"
    }

    private var formIsValid: Bool {
        switch mode {
        case .login: return !identifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !password.isEmpty
        case .register:
            let user = username.trimmingCharacters(in: .whitespacesAndNewlines)
            return (3...24).contains(user.count) && user.range(of: "^[a-zA-Z0-9_]+$", options: .regularExpression) != nil && validEmail && validPassword && acceptTerms
        }
    }

    private var validEmail: Bool {
        let value = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.count <= 254 && value.range(of: "^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$", options: .regularExpression) != nil
    }

    private var validPassword: Bool {
        password.count >= 8 && password.utf8.count <= 72
    }
}
