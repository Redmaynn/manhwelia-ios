import SwiftUI

struct SeriesDetailView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let series: SeriesCard
    @State private var expandedCover = false
    @State private var detail: SeriesDetail?
    @State private var loading = true
    @State private var error: String?
    @State private var ascending = false
    @State private var expanded = false
    @State private var resumeID: String?
    @State private var unreadOnly = false
    @State private var showComments = false
    @State private var chapterQuery = ""
    @State private var coverTint = MWTheme.surface
    @State private var chapterLimit = 50
    private var chapters: [Chapter] { detail?.chapters ?? [] }
    private var filteredChapters: [Chapter] {
        let term = chapterQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let list = chapters.filter {
            (!unreadOnly || api.progress(for: $0.id) == 0) &&
            (term.isEmpty || $0.label.localizedCaseInsensitiveContains(term))
        }
        return ascending ? Array(list.reversed()) : list
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                hero
                actions
                HStack(spacing: 12) {
                    if let rating = (detail?.series ?? series).ratingAvg {
                        Label("\(rating.formatted(.number.precision(.fractionLength(1)))) / 10", systemImage: "star.fill")
                            .foregroundStyle(MWTheme.gold)
                    }
                    if !chapters.isEmpty { Label("\(chapters.count) bölüm", systemImage: "books.vertical") }
                    if let type = (detail?.series ?? series).type, !type.isEmpty { Text(type) }
                }.font(MWType.chapter).foregroundStyle(MWTheme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical,4)
                if let text = (detail?.series ?? series).description, !text.isEmpty {
                    Button { expanded.toggle() } label: {
                        VStack(alignment:.leading,spacing:6){
                        HStack(alignment: .top) {
                            Text(text).lineSpacing(MWTheme.lineGap).font(MWType.body).lineLimit(expanded ? nil : 3)
                                .multilineTextAlignment(.leading).foregroundStyle(MWTheme.muted)
                            Spacer(minLength: 0)
                            }
                            Text(expanded ? "Daha az" : "Devamını göster").font(MWType.chapter).foregroundStyle(MWTheme.purple)
                        }
                    }
                }
                if loading { ProgressView().frame(maxWidth: .infinity) }
                if let error {
                    Text(error).foregroundStyle(.orange)
                    Button("Tekrar dene") { Task { await load() } }
                }
                if !chapters.isEmpty { chapterList }
                else if !loading && error == nil { Text("Henüz bölüm yayımlanmadı.") }
                let related = api.recommendations(for: series.id)
                if !related.isEmpty {
                    ShelfHeading("Benzer seriler")
                    ScrollView(.horizontal,showsIndicators: false) {
                        LazyHStack(spacing: 12) {
                            ForEach(related) { item in
                                NavigationLink { SeriesDetailView(series: item) } label: {
                                    PosterTile(item: item).frame(width: 130)
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
            }.padding(.horizontal,16).padding(.bottom,25)
        }.background(MWTheme.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement:.navigationBarTrailing) {
                if let link = shareURL { ShareLink(item:link).accessibilityLabel("Seriyi paylaş") }
            }
        }
        .sheet(isPresented: $showComments) { CommentsView(targetType: "series", targetId: series.id) }
        .task { if detail == nil { await load() } }
        .onAppear { resumeID = api.localHistory().first { $0.seriesId == series.id }?.chapterId }
    }

    private var shareURL: URL? {
        let raw = series.title.lowercased().replacingOccurrences(of:"ı",with:"i")
            .folding(options:.diacriticInsensitive,locale:Locale(identifier:"en_US_POSIX"))
            .replacingOccurrences(of:"[^a-z0-9]+",with:"-",options:.regularExpression)
            .trimmingCharacters(in:CharacterSet(charactersIn:"-"))
        let slug = String(raw.prefix(100)).trimmingCharacters(in:CharacterSet(charactersIn:"-"))
        return URL(string:"https://manhwelia.com/series/\(slug.isEmpty ? "seri" : slug)-\(series.id)")
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            if let banner = series.bannerUrl ?? series.coverUrl {
                RemoteArtwork(url: api.url(banner), fallback: api.url(series.coverUrl),focusY:0.28)
            } else {
                LinearGradient(colors: [coverTint.opacity(0.55), MWTheme.background], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            LinearGradient(colors: [.clear, coverTint.opacity(0.36),MWTheme.background.opacity(0.96), MWTheme.background],startPoint: .top,endPoint: .bottom)
            HStack(alignment: .bottom,spacing: 14) {
                SeriesCover(path:series.coverUrl,width:116,onColor:{coverTint=$0})
                    .shadow(color:.black.opacity(0.4),radius:8,y:5)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(MWType.chapter).padding(7).background(.black.opacity(0.65), in: Circle()).padding(6)
                    }
                    .onTapGesture { expandedCover = true }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("Kapağı büyüt")
                    .fullScreenCover(isPresented: $expandedCover) {
                        ZStack(alignment: .topTrailing) {
                            Color.black.ignoresSafeArea()
                            RemoteArtwork(url: api.url(series.coverUrl), fit: true)
                                .padding(.vertical, 48)
                            Button { expandedCover = false } label: {
                                Image(systemName: "xmark.circle.fill").font(MWType.large).foregroundStyle(.white).padding()
                            }.accessibilityLabel("Kapat")
                        }
                    }
                VStack(alignment: .leading,spacing: 8) {
                    if let status = series.status { Text(status).font(MWType.chapter).foregroundStyle(MWTheme.mint).padding(.horizontal,8).padding(.vertical,5).background(MWTheme.soft.opacity(0.9),in:Capsule()) }
                    Text(series.title).font(MWType.screen).tracking(-0.6).shadow(color:.black,radius:4,y:1).minimumScaleFactor(0.8).lineLimit(4)
                    Text(series.topics.prefix(3).joined(separator: " • ")).font(MWType.chapter).foregroundStyle(MWTheme.muted)
                }
            }.padding(14)
        }.frame(minHeight: 302,alignment:.bottom).padding(.horizontal,-16)
    }

    @State private var shelfStatus:String?
    private var shelfMenu:some View{
        let key=api.storageKey("shelves")
        return Menu{
            ForEach(["Okuyorum","Daha Sonra","Tamamlananlar"],id:\.self){choice in
                Button{
                    var states=UserDefaults.standard.dictionary(forKey:key) as? [String:String] ?? [:]
                    states[series.id]=choice
                    UserDefaults.standard.set(states,forKey:key)
                    shelfStatus=choice
                }label:{Label(choice,systemImage:shelfStatus==choice ? "checkmark.circle.fill":"circle")}
            }
            if shelfStatus != nil{
                Button("Raftan kaldır",role:.destructive){
                    var states=UserDefaults.standard.dictionary(forKey:key) as? [String:String] ?? [:]
                    states.removeValue(forKey:series.id)
                    UserDefaults.standard.set(states,forKey:key)
                    shelfStatus=nil
                }
            }
        }label:{
            Image(systemName:shelfStatus==nil ? "books.vertical":"books.vertical.fill")
                .frame(width:44,height:44).background(MWTheme.surface,in:RoundedRectangle(cornerRadius:12))
        }.accessibilityLabel("Okuma durumunu değiştir")
        .onAppear{shelfStatus=UserDefaults.standard.dictionary(forKey:key)?[series.id] as? String}
    }

    private var actions: some View {
        let recent = chapters.first { $0.id == resumeID }
        return HStack(spacing: 9) {
            if let target = recent ?? chapters.last {
                NavigationLink { ReaderView(series: series, chapter: target) } label: {
                    Label(recent == nil ? "Okumaya başla" : "Devam · \(target.chapterNumber.formatted())", systemImage: "play.fill")
                        .font(MWType.button).lineLimit(1).minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity).frame(height: 46).background(MWTheme.accent,in: RoundedRectangle(cornerRadius:10))
                }.buttonStyle(.plain).accessibilityIdentifier("series-read")
            }
            SaveButton(item: series)
            shelfMenu
            Button { showComments = true } label: {
                Image(systemName: "text.bubble.fill").frame(width: 46,height: 46).background(MWTheme.surface,in: Circle())
            }.accessibilityLabel("Seri yorumları")
        }
    }

    private var chapterList: some View {
        VStack(spacing: 12) {
            HStack {
                ShelfHeading("Bölümler")
                Text("\(chapters.count)").font(MWType.chapter).foregroundStyle(MWTheme.muted)
                Spacer()
                Button { ascending.toggle() } label: {
                    Label(ascending ? "İlkten" : "Sondan",systemImage: "arrow.up.arrow.down").font(MWType.chapter)
                }
            }
            HStack {
                Image(systemName: "magnifyingglass")
                TextField("Bölüm ara",text: $chapterQuery)
                Button { unreadOnly.toggle() } label: {
                    Label("Açılmamış",systemImage: unreadOnly ? "checkmark.circle.fill" : "circle")
                        .font(MWType.chapter).foregroundStyle(unreadOnly ? MWTheme.mint : MWTheme.muted)
                }
            }.padding(13).background(MWTheme.surface,in: RoundedRectangle(cornerRadius: 13))
            let matches = filteredChapters
            let lastRead = chapters.first { $0.id == resumeID }
            if matches.isEmpty { Text("Eşleşen bölüm yok.").foregroundStyle(MWTheme.muted) }
            LazyVStack(spacing: 0) {
                ForEach(matches.prefix(chapterLimit)) { chapter in
                    NavigationLink { ReaderView(series: series, chapter: chapter) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: api.progressFraction(for: chapter.id) >= 1 ? "checkmark.circle.fill" : (chapter.id == resumeID ? "play.fill" : "book"))
                                .foregroundStyle(api.progressFraction(for: chapter.id) >= 1 || chapter.id == resumeID ? MWTheme.mint : MWTheme.purple)
                                .frame(width: 32,height: 32).background(MWTheme.surface,in: Circle())
                            VStack(alignment: .leading,spacing: 5) {
                                Text(chapter.label).font(MWType.button).lineLimit(1)
                                if let date = chapter.addedDate { Text(date).font(MWType.chapter).foregroundStyle(MWTheme.muted) }
                                if api.progress(for: chapter.id) > 0 {
                                    ProgressView(value: api.progressFraction(for: chapter.id)).tint(MWTheme.mint)
                                    Text(api.progressFraction(for: chapter.id) >= 1 ? "Son sayfaya ulaşıldı" : "Sayfa \(api.progress(for: chapter.id))").font(MWType.chapter).foregroundStyle(MWTheme.muted)
                                }
                            }
                            Spacer()
                            if chapter.id == resumeID {
                                Text("Devam").font(MWTheme.caption).foregroundStyle(MWTheme.purple)
                            } else if let last = lastRead, chapter.chapterNumber > last.chapterNumber, api.progress(for:chapter.id) == 0 {
                                Text("Yeni").font(MWTheme.caption).foregroundStyle(MWTheme.mint)
                            }
                            Image(systemName: "chevron.right").font(MWType.chapter).foregroundStyle(MWTheme.muted)
                        }.padding(.vertical,8).background(chapter.id == resumeID ? MWTheme.raised : Color.clear,in:RoundedRectangle(cornerRadius:12)).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("chapter-"+chapter.id)
                    Divider()
                }
                if matches.count > chapterLimit {
                    Button("Daha fazla bölüm göster") { chapterLimit += 50 }
                        .font(MWType.button).frame(maxWidth: .infinity).padding(14)
                }
            }
            .onChange(of: chapterQuery) { _ in chapterLimit = 50 }
            .onChange(of: unreadOnly) { _ in chapterLimit = 50 }
            .onChange(of: ascending) { _ in chapterLimit = 50 }
        }
    }

    private func load() async {
        loading = true
        error = nil
        defer { loading = false }
        do { detail = try await api.detail(slug: series.slug) }
        catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }
}
