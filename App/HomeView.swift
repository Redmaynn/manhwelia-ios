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
    @Environment(\.horizontalSizeClass) private var horizontalSize

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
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
                ForEach(spotlight?.home ?? HomeSection.defaults) { section in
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
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .toolbar(.hidden, for: .navigationBar)
        .refreshable { api.refreshCatalog(); await load(); await loadSpotlight(force: true) }
        .task { if data == nil { await load() }; await loadSpotlight() }
        .onAppear { history = api.localHistory() }
        .onChange(of:api.user?.id){_ in history=api.localHistory()}
        .onChange(of:api.libraryRevision){_ in history=api.localHistory()}
    }

    @ViewBuilder private func homeSection(_ section: HomeSection) -> some View {
        switch section.key {
        case "spotlight":
            let items=spotlightItems
            if !items.isEmpty{Showcase(items:items,settings:spotlight?.settings ?? SpotlightSettings(),tint:$artworkColor).id(items.map{$0.banner.id}.joined(separator:",")+String(spotlight?.revision ?? 0))}
        case "promotions":
            let banners=(spotlight?.promotions ?? []).compactMap{banner in spotlightSeries.first{Int($0.id)==banner.seriesId}.map{(banner,$0)}}
            if !banners.isEmpty{VStack(alignment:.leading,spacing:10){Text(section.label).font(MWTheme.heading).padding(.horizontal,16);ForEach(banners.indices,id:\.self){idx in SpotlightSlide(banner:banners[idx].0,item:banners[idx].1).frame(height:270).clipShape(RoundedRectangle(cornerRadius:12)).padding(.horizontal,16)}}}
        case "continue": if !history.isEmpty{resumeShelf(title:section.label)}
        case "updates": if let items=data?.latest,!items.isEmpty{updates(items,title:section.label)}
        case "new": shelf(section.label,items:Array((data?.newSeries ?? []).prefix(10)))
        case "weekly": shelf(section.label,items:data?.trending ?? [])
        case "recommendations": shelf(section.label,items:api.recommendations())
        case "popular": ranking(section.label, data?.popular ?? [])
        case "editor": shelf(section.label,items:data?.editorsPicks ?? [])
        default: shelf(section.label,items:section.seriesIds.compactMap{id in spotlightSeries.first{Int($0.id)==id}})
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
