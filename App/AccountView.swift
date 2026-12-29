import SwiftUI

struct AccountView: View {
    @AppStorage("mw-accent") private var accent = "Mor"
    var onGuest: () -> Void = {}
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var success: String?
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
        ScrollViewReader { scroll in
        ScrollView {
            VStack(spacing: 22) {

                if let user = api.user {
                    if let success {
                        Label(success, systemImage: "checkmark.circle.fill").foregroundStyle(MWTheme.mint)
                            .task { try? await Task.sleep(nanoseconds: 3_000_000_000); self.success = nil }
                    }
                    if let banner = user.bannerUrl, let url = api.url(banner) {
                        RemoteArtwork(url: url).frame(height: 108).clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    if let avatar = user.avatarUrl {
                        RemoteArtwork(url: api.url(avatar)).frame(width: 86,height: 86).clipShape(Circle())
                    }
                    Text(user.displayName ?? user.username ?? "Manhwelia okuyucusu").font(MWType.screen)
                    Text("@\(user.username ?? "okuyucu")").foregroundStyle(MWTheme.muted)
                    if let role = user.role { Text(role).font(MWType.chapter).foregroundStyle(MWTheme.purple) }
                    HStack(spacing:16) {
                        Label("\(api.favoriteIDs.count) favori",systemImage:"bookmark.fill")
                        Label("\(api.localHistory().count) seri",systemImage:"book.fill")
                    }.font(MWType.button).foregroundStyle(MWTheme.muted)
                    Button(role: .destructive) { Task { await api.logout() } } label: { Label("Oturumu kapat", systemImage: "rectangle.portrait.and.arrow.right") }
                        .buttonStyle(.bordered).tint(.red)
                    NavigationLink { ProfileEditView() } label: { Label("Profil bilgilerini düzenle", systemImage: "person.crop.circle.badge.checkmark").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(.bordered).tint(MWTheme.purple)
                } else {
                    AuthenticationView(onGuest: onGuest, success: $success, scroll: scroll)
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
                    Text("Uygulama ayarları").font(MWType.section)
                    Picker("Vurgu rengi",selection:$accent) {
                        ForEach(["Mor","Nane","Altın"],id:\.self) { Text($0) }
                    }.pickerStyle(.segmented)
                    Button { showReadingSettings = true } label: {
                        HStack {
                            Label("Okuma tercihleri", systemImage: "book")
                            Spacer()
                            Image(systemName: "chevron.right").font(MWType.chapter).foregroundStyle(MWTheme.muted)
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
                .font(MWType.chapter).tint(MWTheme.muted)
            }.padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        }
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
}
