import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var data: HomePayload?
    @State private var loading = true
    @State private var error: String?
    @State private var history: [ReadingHistoryItem] = []
    @State private var artworkColor = MWTheme.purple
    @State private var spotlight: SpotlightConfiguration?
    @State private var spotlightSeries: [SeriesCard] = []
    @State private var showAllUpdates = false
    @State private var surprise: SeriesCard?
    @Environment(\.horizontalSizeClass) private var horizontalSize

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 30) {
                if let notice=api.libraryNotice{Text(notice).font(MWType.chapter).foregroundStyle(.orange).padding(.horizontal,16)}
                if api.offlineCatalog {
                    Label("Çevrimdışı · Son kaydedilen katalog", systemImage: "wifi.slash").font(MWType.chapter).foregroundStyle(MWTheme.muted).padding(.horizontal, 18)
                }
                if let error {
                    HStack {
                        Text(error).font(MWType.secondary)
                        Spacer()
                        Button("Tekrar dene") { Task { await load() } }.tint(MWTheme.purple)
                    }.padding().background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 14)).padding(.horizontal)
                }
                if loading && data == nil {
                    ArtworkSkeleton().frame(height: 246).padding(.horizontal)
                    HStack { ForEach(0..<3) { _ in ArtworkSkeleton().frame(height: 160) } }.padding(.horizontal)
                }
                if api.canManageSpotlight {
                    NavigationLink { SpotlightStudio() } label: {
                        Label("Vitrini düzenle", systemImage: "slider.horizontal.3").font(MWType.chapter)
                            .frame(maxWidth: .infinity, alignment: .trailing).padding(.horizontal, 18)
                    }.buttonStyle(PressFeedback())
                }
                ForEach(spotlight?.homeConfigured == true ? (spotlight?.home ?? HomeSection.defaults) : HomeSection.defaults) { section in
                    if section.enabled { homeSection(section) }
                }
            }.padding(.top,0).padding(.bottom,26)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                    Brand()
                    Spacer()
                    NavigationLink { CatalogView(pushed:true) } label: {
                        Image(systemName: "magnifyingglass").font(MWType.card).frame(width: 44,height: 44)
                            .foregroundStyle(MWTheme.lavender)
                    }.accessibilityLabel("Seri ara")
                    NavigationLink { AccountView() } label: {
                        if let path = api.user?.avatarUrl {
                            RemoteArtwork(url: api.url(path)).frame(width:32,height:32).clipShape(Circle())
                        } else { Image(systemName:"person.crop.circle").foregroundStyle(MWTheme.lavender).font(MWType.screen).frame(width:44,height:44) }
                    }.accessibilityLabel("Profilim")
                }.padding(.horizontal,18)
                .padding(.vertical, 4)
                .background(MWTheme.background)
        }
        .background(LinearGradient(colors: [artworkColor.opacity(0.19), MWTheme.background, MWTheme.background], startPoint: .topLeading, endPoint: .bottom).background(MWTheme.background).ignoresSafeArea())
        .sheet(item: $surprise) { item in NavigationStack { SeriesDetailView(series:item) } }
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .toolbar(.hidden, for: .navigationBar)
        .refreshable { api.refreshCatalog(); await load(); await loadSpotlight(force: true) }
        .task { if data == nil { await load() }; await loadSpotlight() }
        .onAppear { history = api.localHistory() }
        .onChange(of:api.user?.id){_ in history=api.localHistory()}
        .onChange(of:api.libraryRevision){_ in history=api.localHistory()}
    }

    @ViewBuilder private func homeSection(_ section: HomeSection) -> some View {
        if !section.seriesIds.isEmpty {
            collection(section, items:section.seriesIds.compactMap{id in spotlightSeries.first{Int($0.id)==id}})
        } else {
        switch section.key {
        case "spotlight":
            let items=spotlightItems
            if !items.isEmpty{Showcase(items:items,settings:spotlight?.settings ?? SpotlightSettings(),tint:$artworkColor).id(items.map{$0.banner.id}.joined(separator:",")+String(spotlight?.revision ?? 0))}
        case "promotions":
            let banners=(spotlight?.promotions ?? []).compactMap{banner in spotlightSeries.first{Int($0.id)==banner.seriesId}.map{(banner,$0)}}
            if !banners.isEmpty{VStack(alignment:.leading,spacing:10){Text(section.label).font(MWTheme.heading).padding(.horizontal,16);ForEach(banners.indices,id:\.self){idx in SpotlightSlide(banner:banners[idx].0,item:banners[idx].1).frame(height:270).clipShape(RoundedRectangle(cornerRadius:12)).padding(.horizontal,16)}}}
        case "continue": if !history.isEmpty{resumeShelf(title:section.label)}
        case "updates": if let items=data?.latest,!items.isEmpty{updates(items,title:section.label)}
        case "new": collection(section,items:data?.newSeries ?? [])
        case "weekly": collection(section,items:data?.trending ?? [])
        case "recommendations": collection(section,items:recommended)
        case "popular": collection(section,items:data?.popular ?? [])
        case "editor": collection(section,items:data?.editorsPicks ?? [])
        case "genres": genreShelf(section.label)
        case "completed": shelf(section.label,items:spotlightSeries.filter { ["completed","tamamlandı","complete"].contains($0.status?.lowercased() ?? "") })
        case "rated": shelf(section.label,items:Array(spotlightSeries.filter{$0.ratingAvg != nil}.sorted{($0.ratingAvg ?? 0) > ($1.ratingAvg ?? 0)}.prefix(10)))
        case "hidden": shelf(section.label,items:Array(spotlightSeries.reversed().filter{item in !history.contains{$0.seriesId == item.id} && !api.favoriteIDs.contains(item.id)}.prefix(6)))
        case "random": if !spotlightSeries.isEmpty { randomCard }
        default: shelf(section.label,items:section.seriesIds.compactMap{id in spotlightSeries.first{Int($0.id)==id}})
        }
        }
    }

    @ViewBuilder private func collection(_ section:HomeSection, items:[SeriesCard]) -> some View {
        let limited = Array(items.prefix(max(1,min(30,section.limit ?? 10))))
        switch section.layout ?? "automatic" {
        case "ranking": ranking(section.label,limited)
        case "list": weekly(section.label,items:limited)
        default: if section.key == "popular" && section.layout != "poster" { ranking(section.label,limited) } else if section.key == "weekly" && section.layout != "poster" { weekly(section.label,items:limited) } else { shelf(section.label,items:limited) }
        }
    }

    @ViewBuilder private func ranking(_ title: String, _ items: [SeriesCard]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                ShelfHeading(title).padding(.horizontal,16)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 20) {
                        ForEach(0..<min(items.count,10), id: \.self) { index in
                            NavigationLink(value: items[index]) {
                                VStack(alignment:.leading, spacing: 8) {
                                    CoverView(path: items[index].coverUrl,width:128)
                                        .overlay(alignment:.bottomLeading) {
                                            Text(String(index+1)).font(MWType.rank)
                                                .tracking(-2).foregroundStyle(index == 0 ? MWTheme.gold : Color.white)
                                                .shadow(color:.black.opacity(0.8),radius:5,y:2).offset(x:-26,y:10)
                                        }.padding(.leading,26)
                                    Text(items[index].title).font(MWType.card).lineLimit(2,reservesSpace:true)
                                        .multilineTextAlignment(.leading)
                                }.frame(width:154)
                            }.buttonStyle(PressFeedback())
                        }
                    }.padding(.horizontal,16)
                }
            }
        }
    }

    private func updates(_ items:[SeriesCard],title:String) -> some View {
        LazyVStack(spacing: 8) {
            HStack {
                ShelfHeading(title)
                Spacer()
                if items.count > 4 {
                    Button(showAllUpdates ? "Daha az" : "Daha fazla") { showAllUpdates.toggle() }
                        .font(MWType.button).foregroundStyle(MWTheme.purple)
                }
            }
            ForEach(items.prefix(showAllUpdates ? items.count : 4)) { item in
                NavigationLink(value: item) {
                    HStack(spacing: 13) {
                        CoverView(path: item.coverUrl, width: 54)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(item.title).font(MWType.card).lineLimit(2).multilineTextAlignment(.leading)
                            HStack(spacing: 7) {
                                if let number = api.latestNumber(item.id) {
                                    Text("Bölüm \(number.formatted())").font(MWType.chapter).foregroundStyle(MWTheme.purple)
                                }
                                if let date = api.latestDate(item.id) {
                                    Text(String(date.prefix(10)).split(separator:"-").reversed().joined(separator:".")).font(MWType.chapter).foregroundStyle(MWTheme.muted)
                                }
                            }
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(MWType.chapter).foregroundStyle(MWTheme.muted)
                    }.padding(6).contentShape(Rectangle())
                }.buttonStyle(PressFeedback())
                Divider().overlay(MWTheme.surface)
            }
        }.padding(.horizontal,18)
    }

    private func resumeShelf(title:String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ShelfHeading(title).padding(.horizontal, 18)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(Array(history.prefix(8))) { item in
                        let series = SeriesCard(id: item.seriesId, slug: item.seriesSlug, title: item.seriesTitle, description: nil, type: nil, status: nil, coverUrl: item.coverUrl, bannerUrl: nil, ratingAvg: nil, ratingCount: nil, totalChapters: nil, genres: nil)
                        let chapter = Chapter(id: item.chapterId, seriesId: item.seriesId, chapterNumber: item.chapterNumber, title: item.chapterTitle, slug: item.chapterSlug, pageCount: 0, publishState: "published")
                        NavigationLink {
                            ReaderView(series: series, chapter: chapter)
                        } label: {
                            HStack(spacing: 12) {
                                CoverView(path: item.coverUrl, width: 60)
                                VStack(alignment: .leading, spacing: 7) {
                                    Text(item.seriesTitle).font(MWType.card).lineLimit(2).multilineTextAlignment(.leading).minimumScaleFactor(0.87)
                                    Text("Bölüm \(item.chapterNumber.formatted())").font(MWType.chapter).foregroundStyle(MWTheme.muted)
                                    if api.progress(for: item.chapterId) > 0 {
                                        ProgressView(value: api.progressFraction(for: item.chapterId)).tint(MWTheme.purple)
                                        Text("Sayfa \(api.progress(for: item.chapterId))").font(MWType.chapter).foregroundStyle(MWTheme.muted)
                                    }

                                }
                                Spacer(minLength: 0)
                                Image(systemName:"play.circle.fill").font(MWType.screen).foregroundStyle(MWTheme.lavender)
                            }.padding(8).frame(width: 268, alignment: .leading)
                             .background(LinearGradient(colors:[MWTheme.raised,MWTheme.surface],startPoint:.leading,endPoint:.trailing),in:RoundedRectangle(cornerRadius:16))
                        }.buttonStyle(PressFeedback())
                    }
                }.padding(.horizontal, 18)
            }
        }
    }


    @ViewBuilder
    private func shelf(_ title: String, items: [SeriesCard]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                ShelfHeading(title).padding(.horizontal,18)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 13) {
                        ForEach(items) { item in
                            NavigationLink(value: item) { PosterTile(item: item).frame(width: horizontalSize == .regular ? 164 : 132) }.buttonStyle(PressFeedback())
                        }
                    }.padding(.horizontal,18)
                }
            }
        }
    }

    private var recommended: [SeriesCard] {
        let personal = api.recommendations()
        return personal.isEmpty ? Array((data?.popular ?? []).filter { item in !history.contains { $0.seriesId == item.id } }.prefix(6)) : personal
    }

    private func weekly(_ title: String, items: [SeriesCard]) -> some View {
        VStack(alignment:.leading, spacing:12) {
            if !items.isEmpty {
                ShelfHeading(title)
                ForEach(Array(items.prefix(5).enumerated()), id: \.element.id) { index, item in
                    NavigationLink(value:item) {
                        HStack(spacing:14) {
                            Text(String(format:"%02d",index+1)).font(MWType.screen).foregroundStyle(MWTheme.lavender)
                            CoverView(path:item.coverUrl,width:52)
                            VStack(alignment:.leading,spacing:6) {
                                Text(item.title).font(MWType.card).lineLimit(2)
                                Label(item.displayRating,systemImage:"star.fill").font(MWType.chapter).foregroundStyle(MWTheme.gold)
                            }
                            Spacer()
                            Image(systemName:"chevron.right").foregroundStyle(MWTheme.muted)
                        }.padding(10).background(MWTheme.surface,in:RoundedRectangle(cornerRadius:12))
                    }.buttonStyle(PressFeedback())
                }
            }
        }.padding(.horizontal,18)
    }

    private func genreShelf(_ title: String) -> some View {
        let topics = Array(Set(spotlightSeries.flatMap(\.topics))).sorted()
        return VStack(alignment:.leading,spacing:12) {
            if !topics.isEmpty {
                ShelfHeading(title).padding(.horizontal,18)
                ScrollView(.horizontal,showsIndicators:false) {
                    LazyHGrid(rows:[GridItem(.fixed(84)),GridItem(.fixed(84))],spacing:10) {
                        ForEach(topics,id:\.self) { topic in
                            NavigationLink { CatalogView(pushed:true,initialGenre:topic) } label: {
                                ZStack(alignment:.bottomLeading) {
                                    RemoteArtwork(url:api.url(spotlightSeries.first{$0.topics.contains(topic)}?.coverUrl))
                                    LinearGradient(colors:[.clear,MWTheme.background.opacity(0.95)],startPoint:.top,endPoint:.bottom)
                                    Text(topic).font(MWType.card).padding(10)
                                }.frame(width:140,height:84).clipped().clipShape(RoundedRectangle(cornerRadius:12))
                            }.buttonStyle(PressFeedback())
                        }
                    }.padding(.horizontal,18)
                }
            }
        }
    }

    private var randomCard: some View {
        VStack(alignment:.leading,spacing:14) {
            Image(systemName:"sparkles").font(.system(size:34)).foregroundStyle(MWTheme.lavender)
            Text("Bugün ne okusam?").font(MWType.screen)
            Text("Yeni bir hikâye keşfetmeye hazır mısın?").font(MWType.secondary)
            Button { surprise = spotlightSeries.randomElement() } label: {
                Label("Bana bir seri öner",systemImage:"dice.fill").font(MWType.button).padding(12).background(MWTheme.accent,in:RoundedRectangle(cornerRadius:10))
            }.buttonStyle(PressFeedback())
        }.frame(maxWidth:.infinity,alignment:.leading).padding(22).background(LinearGradient(colors:[MWTheme.raised,MWTheme.surface],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:18)).padding(.horizontal,18)
    }

    private var spotlightItems: [(banner: SpotlightBanner, series: SeriesCard)] {
        if spotlight?.settings.enabled == false {return []}
        if let spotlight, spotlight.configured {
            return spotlight.items.compactMap { banner in
                guard let series = spotlightSeries.first(where: { Int($0.id) == banner.seriesId }) else { return nil }
                return (banner, series)
            }
        }
        return (data?.featured ?? []).map { (SpotlightBanner.fallback($0,editor: data?.editorsPicks?.isEmpty == false),$0) }
    }
    private func loadSpotlight(force: Bool = false) async {
        do {
            let config = try await api.publicSpotlight(force: force)
            let cards = try await api.discover()
            try Task.checkCancellation()
            spotlightSeries = cards
            spotlight = config
        } catch { }
    }

    private func load() async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            data = try await api.home()
            if data?.featured?.isEmpty != false { error = "Henüz yayımlanmış seri yok." }
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }
}
