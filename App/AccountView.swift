import SwiftUI

struct AccountView: View {
    @AppStorage("mw-accent") private var accent = "Mor"
    @Environment(\.dismiss) private var dismiss
    var onGuest: (() -> Void)? = nil
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var success: String?
    @AppStorage("mw-silence-updates") private var silenceUpdates=false
    @AppStorage("mw-data-saver") private var saver=false
    @State private var cacheCleared = false
    @State private var showReadingSettings = false
    @State private var showAccountSettings = false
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
            VStack(spacing: 16) {

                if let user = api.user {
                    if let success {
                        Label(success, systemImage: "checkmark.circle.fill").foregroundStyle(MWTheme.mint)
                            .task { try? await Task.sleep(nanoseconds: 3_000_000_000); self.success = nil }
                    }
                    VStack(alignment:.leading,spacing:12){
                        ZStack(alignment:.bottomLeading){
                            MWTheme.accent
                            if let banner=user.bannerUrl { RemoteArtwork(url:api.url(banner)) }
                            LinearGradient(colors:[.clear,MWTheme.soft.opacity(0.94)],startPoint:.top,endPoint:.bottom)
                            HStack(spacing:12){
                                Group{
                                    if let avatar=user.avatarUrl{RemoteArtwork(url:api.url(avatar))}
                                    else{Image(systemName:"person.fill").font(MWType.screen).frame(maxWidth:.infinity,maxHeight:.infinity).background(MWTheme.raised)}
                                }.frame(width:60,height:60).clipShape(Circle()).overlay{Circle().stroke(MWTheme.lavender,lineWidth:2)}
                                VStack(alignment:.leading,spacing:4){
                                    Text(user.displayName ?? user.username ?? "Okuyucu").font(MWType.section).lineLimit(2)
                                    Text("@"+(user.username ?? "okuyucu")).font(MWType.secondary)
                                    if let role=user.role{Text(role).font(MWType.chapter).foregroundStyle(MWTheme.lavender)}
                                }
                            }.padding(16)
                        }.frame(minHeight:160).clipShape(RoundedRectangle(cornerRadius:18))
                        HStack{
                            Label("\(api.favoriteIDs.count) favori",systemImage:"bookmark.fill")
                            Spacer()
                            Label("\(Set(api.localHistory().map(\.seriesId)).count) seri",systemImage:"book.fill")
                        }.font(MWType.card).foregroundStyle(MWTheme.lavender).padding(.horizontal,8)
                    }
                    NavigationLink { ProfileEditView() } label: { Label("Profil bilgilerini düzenle", systemImage: "person.crop.circle.badge.checkmark").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(.bordered).tint(MWTheme.purple)
                } else {
                    AuthenticationView(onGuest: onGuest ?? { dismiss() }, success: $success, scroll: scroll)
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
                if api.user != nil { Button(role:.destructive){Task{await api.logout()}}label:{Label("Oturumu kapat",systemImage:"rectangle.portrait.and.arrow.right")}.foregroundStyle(MWTheme.danger) }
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
        .toolbar { ToolbarItem(placement:.topBarTrailing){Button{showAccountSettings=true}label:{Image(systemName:"gearshape")}.accessibilityLabel("Ayarlar")} }
        .sheet(isPresented:$showAccountSettings){NavigationStack{ScrollView{VStack(alignment:.leading,spacing:18){
                VStack(alignment: .leading, spacing: 12) {
                    ShelfHeading("Görünüm ve okuma")
                    HStack(spacing:12){ForEach(["Mor","Nane","Altın"],id:\.self){name in Button{accent=name}label:{VStack(spacing:8){Circle().fill(name=="Nane" ? MWTheme.mint : name=="Altın" ? MWTheme.gold : MWTheme.purple).frame(width:32,height:32).overlay{if accent==name {Image(systemName:"checkmark").foregroundStyle(MWTheme.background)}};Text(name).font(MWType.chapter)}.frame(maxWidth:.infinity).padding(12).background(MWTheme.surface,in:RoundedRectangle(cornerRadius:12))}.buttonStyle(.plain)}}
                    Button { showReadingSettings = true } label: {
                        HStack {
                            Label("Okuma tercihleri", systemImage: "book")
                            Spacer()
                            Image(systemName: "chevron.right").font(MWType.chapter).foregroundStyle(MWTheme.muted)
                        }.frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Divider()
                    Toggle("Yeni sürüm uyarıları",isOn:Binding(get:{!silenceUpdates},set:{silenceUpdates = !$0})).tint(MWTheme.deep)
                    Divider()
                    ShelfHeading("Veri ve depolama")
                    Toggle("Yalnızca görünen sayfaları yükle",isOn:$saver).tint(MWTheme.deep)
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

                Link("Gizlilik",destination:URL(string:"https://manhwelia.com/legal#privacy")!)
                Link("Kullanım koşulları",destination:URL(string:"https://manhwelia.com/legal#terms")!)
            }.padding(20)}.background(MWTheme.background).navigationTitle("Ayarlar").toolbar{Button("Bitti"){showAccountSettings=false}}.sheet(isPresented:$showReadingSettings){ReaderSettingsView(api:api,layout:$readerLayout,direction:$readerDirection,autoScroll:$readerAutoScroll,speed:$readerSpeed,background:$readerBackground,gap:$readerGap,dim:$readerDim)}}}
        .sheet(isPresented: $showReadingSettings) {
            ReaderSettingsView(api: api, layout: $readerLayout, direction: $readerDirection, autoScroll: $readerAutoScroll,
                               speed: $readerSpeed, background: $readerBackground, gap: $readerGap, dim: $readerDim)
        }
        .task { if !api.authChecked { await api.loadSession() } }
    }
}
