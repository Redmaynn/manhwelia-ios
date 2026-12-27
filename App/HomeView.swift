import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var data: HomePayload?
    @State private var loading = true
    @State private var error: String?
    @State private var history: [ReadingHistoryItem] = []
    @State private var artworkColor = MWTheme.purple

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if api.offlineCatalog {
                    Label("Çevrimdışı · Son kaydedilen katalog", systemImage: "wifi.slash").font(.caption).foregroundStyle(MWTheme.muted).padding(.horizontal, 18)
                }
                if let error {
                    HStack {
                        Text(error).font(.footnote)
                        Spacer()
                        Button("Tekrar dene") { Task { await load() } }.tint(MWTheme.purple)
                    }.padding().background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 14)).padding(.horizontal)
                }
                if loading && data == nil {
                    ArtworkSkeleton().frame(height: 246).padding(.horizontal)
                    HStack { ForEach(0..<3) { _ in ArtworkSkeleton().frame(height: 160) } }.padding(.horizontal)
                }
                if let items = data?.featured, !items.isEmpty {
                    Showcase(items: items, editor: data?.editorsPicks?.isEmpty == false, tint: $artworkColor).id(items.map(\.id))
                }
                if !history.isEmpty { resumeShelf }
                if let data {
                    let latest = data.latest ?? []
                    if !latest.isEmpty { updates(latest) }
                    shelf("Haftanın popülerleri", items: data.trending ?? [])
                    shelf("Editörün seçimi", items: data.editorsPicks ?? [])
                    shelf("Sana özel", items: api.recommendations())
                    if let popular = data.popular, popular.count > 1 { shelf("Popüler seriler", items: popular) }
                    shelf("Yeni eklenenler", items: Array((data.newSeries ?? []).prefix(6)))
                }
            }.padding(.top,6).padding(.bottom,26)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                    Brand()
                    Spacer()
                    NavigationLink { CatalogView() } label: {
                        Image(systemName: "magnifyingglass").font(.headline).frame(width: 44,height: 44)
                            .background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 11))
                    }.accessibilityLabel("Seri ara")
                }.padding(.horizontal,18)
                .padding(.vertical, 4)
                .background(MWTheme.background)
        }
        .background(LinearGradient(colors: [artworkColor.opacity(0.19), MWTheme.background, MWTheme.background], startPoint: .topLeading, endPoint: .bottom).background(MWTheme.background).ignoresSafeArea())
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .toolbar(.hidden, for: .navigationBar)
        .refreshable { api.refreshCatalog(); await load() }
        .task { if data == nil { await load() } }
        .onAppear { history = api.localHistory() }
    }

    private func updates(_ items: [SeriesCard]) -> some View {
        LazyVStack(spacing: 8) {
            NavigationLink { CatalogView() } label: {
                HStack {
                    Text("Son güncellenenler").font(.title3.bold())
                    Spacer()
                    Text("Tümü").font(.footnote.bold()).foregroundStyle(MWTheme.purple)
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(MWTheme.purple)
                }
            }.buttonStyle(.plain)
            ForEach(items.prefix(6)) { item in
                NavigationLink(value: item) {
                    HStack(spacing: 13) {
                        CoverView(path: item.coverUrl, width: 40)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(item.title).font(.subheadline.bold()).lineLimit(2).multilineTextAlignment(.leading)
                            if let number = api.latestNumber(item.id) {
                                Text("Bölüm \(number.formatted())").font(.caption.bold()).foregroundStyle(MWTheme.mint)
                            }
                            if let date = api.latestDate(item.id) {
                                Text(date.prefix(10)).font(.caption2).foregroundStyle(MWTheme.muted)
                            }
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(MWTheme.muted)
                    }.padding(6).contentShape(Rectangle())
                }.buttonStyle(.plain)
                Divider().overlay(MWTheme.surface)
            }
        }.padding(.horizontal,18)
    }

    private var resumeShelf: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Okumaya devam et").font(.title3.bold()).padding(.horizontal, 18)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(Array(history.prefix(8))) { item in
                        let series = SeriesCard(id: item.seriesId, slug: item.seriesSlug, title: item.seriesTitle, description: nil, type: nil, status: nil, coverUrl: item.coverUrl, bannerUrl: nil, ratingAvg: nil, ratingCount: nil, totalChapters: nil, genres: nil)
                        let chapter = Chapter(id: item.chapterId, seriesId: item.seriesId, chapterNumber: item.chapterNumber, title: item.chapterTitle, slug: item.chapterSlug, pageCount: 0, publishState: "published")
                        NavigationLink {
                            ReaderView(series: series, chapter: chapter)
                        } label: {
                            HStack(spacing: 12) {
                                CoverView(path: item.coverUrl, width: 52)
                                VStack(alignment: .leading, spacing: 7) {
                                    Text(item.seriesTitle).font(.subheadline.bold()).lineLimit(2)
                                    Text("Bölüm \(item.chapterNumber.formatted())").font(.caption).foregroundStyle(MWTheme.muted)
                                    if api.progress(for: item.chapterId) > 0 {
                                        ProgressView(value: api.progressFraction(for: item.chapterId)).tint(MWTheme.purple)
                                        Text("Sayfa \(api.progress(for: item.chapterId))").font(.caption2).foregroundStyle(MWTheme.muted)
                                    }
                                    Label("Devam et", systemImage: "play.fill").font(.caption.bold()).foregroundStyle(MWTheme.purple)
                                }
                                Spacer(minLength: 0)
                            }.padding(9).frame(width: 235, alignment: .leading)
                             .background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 18)
            }
        }
    }


    @ViewBuilder
    private func shelf(_ title: String, items: [SeriesCard]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(.title3.bold()).padding(.horizontal,18)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 13) {
                        ForEach(items) { item in
                            NavigationLink(value: item) { PosterTile(item: item).frame(width: 116) }.buttonStyle(.plain)
                        }
                    }.padding(.horizontal,18)
                }
            }
        }
    }

    private func load() async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            data = try await api.home()
            if data?.latest?.isEmpty != false { error = "Henüz yayımlanmış seri yok." }
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }
}
