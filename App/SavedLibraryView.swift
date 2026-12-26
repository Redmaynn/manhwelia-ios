import SwiftUI

struct SavedLibraryView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var saved: [SeriesCard] = []
    @State private var history: [ReadingHistoryItem] = []
    @State private var error: String?
    @State private var selection = 0
    @State private var loading = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Kütüphane").font(.system(size: 30,weight: .black,design: .rounded))
                ZStack(alignment: .bottomLeading) {
                    Color.clear.frame(height: 130).overlay { Image("HomeArtwork").resizable().scaledToFill() }.clipped()
                    LinearGradient(colors: [.black.opacity(0.15),MWTheme.background.opacity(0.94)],startPoint: .top,endPoint: .bottom)
                    HStack(spacing: 20) {
                        Label("\(api.favoriteIDs.count) kayıt",systemImage: "bookmark.fill")
                        Label("\(history.count) geçmiş",systemImage: "clock.fill")
                    }.font(.subheadline.bold()).padding()
                }.frame(height: 130).clipShape(RoundedRectangle(cornerRadius: 16))
                Picker("Kütüphane", selection: $selection) {
                    Text("Kaydedilenler").tag(0)
                    Text("Okuma geçmişi").tag(1)
                }.pickerStyle(.segmented)
                if selection == 0 {
                    if loading { ArtworkSkeleton().frame(height: 150) }
                    if let error { Text(error).font(.caption).foregroundStyle(MWTheme.muted); Button("Tekrar dene") { Task { await load() } } }
                    if saved.isEmpty && !loading && error == nil { NavigationLink { CatalogView() } label: { Label("İlk serini keşfet",systemImage: "safari.fill").frame(maxWidth: .infinity).padding() } }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 135), spacing: 14)], spacing: 18) {
                        ForEach(saved) { item in
                            NavigationLink(value: item) {
                                PosterTile(item: item)
                            }.buttonStyle(.plain)
                        }
                    }
                } else {
                    if history.isEmpty { Text("Okuduğun bölümler burada görünecek.").foregroundStyle(MWTheme.muted) }
                    ForEach(history) { item in
                        let series = SeriesCard(id: item.seriesId, slug: item.seriesSlug, title: item.seriesTitle, description: nil, type: nil, status: nil, coverUrl: item.coverUrl, bannerUrl: nil, ratingAvg: nil, ratingCount: nil, totalChapters: nil, genres: nil)
                        let chapter = Chapter(id: item.chapterId, seriesId: item.seriesId, chapterNumber: item.chapterNumber, title: item.chapterTitle, slug: item.chapterSlug, pageCount: 0, publishState: "published")
                        NavigationLink { ReaderView(series: series, chapter: chapter) } label: {
                            HStack(spacing: 13) {
                                CoverView(path: item.coverUrl, width: 66)
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(item.seriesTitle).font(.headline)
                                    Text("Bölüm \(item.chapterNumber.formatted())").font(.caption).foregroundStyle(MWTheme.muted)
                                    ProgressView(value: api.progressFraction(for: item.chapterId)).tint(MWTheme.purple)
                                }
                                Image(systemName: "play.circle.fill").font(.title).foregroundStyle(MWTheme.purple)
                            }.padding(10).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                        }.buttonStyle(.plain)
                    }
                }
                Text("Kaydedilenler ve okuma konumu bu cihazda saklanır.").font(.caption).foregroundStyle(MWTheme.muted)
            }.padding(18)
        }
        .background(MWTheme.backdrop.ignoresSafeArea())
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: api.favoriteIDs) { await load() }
        .onAppear { history = api.localHistory() }
        .refreshable { await load() }
    }

    private func load() async {
        history = api.localHistory()
        loading = true
        error = nil
        do { saved = try await api.savedSeries() }
        catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        loading = false
    }
}
