import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var data: HomePayload?
    @State private var loading = true
    @State private var error: String?
    @State private var history: [ReadingHistoryItem] = []
    @State private var featuredIndex = 0
    @State private var catalogFallback: [SeriesCard] = []
    @State private var artworkColor = MWTheme.purple
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Manhwelia").font(.system(size: 26, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                    }
                    Spacer()
                    NavigationLink { CatalogView() } label: { Image(systemName: "magnifyingglass").font(.title3).foregroundStyle(.white).frame(width: 44, height: 44) }
                }.padding(.horizontal, 18).padding(.top, 10)
                if data == nil {
                    ZStack(alignment: .bottomLeading) {
                        Image("HomeArtwork").resizable().scaledToFill()
                        LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                        VStack(alignment: .leading, spacing: 7) {
                            Text("Manhwelia").font(.largeTitle.weight(.heavy))
                            Text("Manhwa dünyanı keşfet").font(.subheadline).foregroundStyle(.white.opacity(0.8))
                        }.padding(20)
                    }.frame(height: 210).clipped().clipShape(RoundedRectangle(cornerRadius: 22)).padding(.horizontal, 18)
                }
                if loading {
                    HStack(spacing: 12) { ForEach(0..<3) { _ in ArtworkSkeleton().frame(height: 145) } }.padding(.horizontal, 18)
                }
                if !history.isEmpty { resumeShelf }
                if let error, data == nil, catalogFallback.isEmpty { errorCard(error) }
                if !catalogFallback.isEmpty {
                    shelf("Seriler", subtitle: "Kütüphaneyi keşfet", items: catalogFallback)
                }
                if let data {
                    if let announcement = data.announcements?.first { announcementBanner(announcement) }
                    let highlights = Array((data.featured?.isEmpty == false ? data.featured! : (data.trending?.isEmpty == false ? data.trending! : data.latest ?? [])).prefix(5))
                    if !highlights.isEmpty {
                        TabView(selection: $featuredIndex) {
                            ForEach(highlights.indices, id: \.self) { index in
                                featuredBanner(highlights[index]).tag(index)
                            }
                        }.tabViewStyle(.page(indexDisplayMode: .always)).frame(height: 360)
                        .task(id: highlights.map(\.id)) {
                            guard highlights.count > 1, !reduceMotion else { return }
                            while !Task.isCancelled {
                                try? await Task.sleep(nanoseconds: 5_000_000_000)
                                guard !Task.isCancelled else { return }
                                withAnimation(.easeInOut(duration: 0.45)) { featuredIndex = (featuredIndex + 1) % highlights.count }
                            }
                        }
                    }
                    shelf("Şimdi yükselişte", subtitle: "Okurların konuştuğu seriler", items: data.trending ?? [])
                    shelf("Son güncellenenler", subtitle: "Yeni bölümleri keşfet", items: data.latest ?? [])
                    shelf("Sana özel öneriler", subtitle: "Okuduğun türlere göre", items: api.recommendations())
                    shelf("Editörün seçtikleri", subtitle: "Manhwelia ekibinden öneriler", items: data.editorsPicks ?? [])
                    shelf("Popüler seriler", subtitle: "Topluluğun favorileri", items: data.popular ?? [])
                    shelf("Yeni eklenenler", subtitle: "Yeni hikâyeler keşfet", items: data.newSeries ?? [])
                }
            }.padding(.vertical, 12)
        }
        .background(LinearGradient(colors: [artworkColor.opacity(0.33), MWTheme.background, MWTheme.background], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .toolbar(.hidden, for: .navigationBar)
        .refreshable { await load(); await loadHistory() }
        .task { if data == nil { await load() } }
        .task(id: api.user?.id) { await loadHistory() }
        .onAppear { Task { await loadHistory() } }
    }

    private var resumeShelf: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Kaldığın yerden devam et").font(.title3.bold()).padding(.horizontal, 18)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Array(history.prefix(8))) { item in
                        let series = SeriesCard(id: item.seriesId, slug: item.seriesSlug, title: item.seriesTitle, description: nil, type: nil, status: nil, coverUrl: item.coverUrl, bannerUrl: nil, ratingAvg: nil, ratingCount: nil, totalChapters: nil, genres: nil)
                        let chapter = Chapter(id: item.chapterId, seriesId: item.seriesId, chapterNumber: item.chapterNumber, title: item.chapterTitle, slug: item.chapterSlug, pageCount: 0, publishState: "published")
                        NavigationLink {
                            ReaderView(series: series, chapter: chapter)
                        } label: {
                            HStack(spacing: 12) {
                                CoverView(path: item.coverUrl, width: 62)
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
                            }.padding(12).frame(width: 260, alignment: .leading)
                             .background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 20))
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 18)
            }
        }
    }

    private func loadHistory() async {
        history = api.localHistory()
    }

    private func announcementBanner(_ item: Announcement) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label("DUYURU", systemImage: "megaphone.fill").font(.system(size: 10, weight: .black)).tracking(1.5).foregroundStyle(MWTheme.purple)
            Text(item.title).font(.subheadline.bold())
            Text(item.content).font(.caption).foregroundStyle(MWTheme.muted).lineLimit(3)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(15)
            .background(LinearGradient(colors: [MWTheme.surface, MWTheme.surface.opacity(0.72)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 17).stroke(MWTheme.purple.opacity(0.22), lineWidth: 1)).padding(.horizontal, 17)
    }

    private func featuredBanner(_ item: SeriesCard) -> some View {
        NavigationLink(value: item) {
            ZStack(alignment: .bottomLeading) {
                RemoteArtwork(url: api.url(item.bannerUrl ?? item.coverUrl), onColor: { color in
                    if !reduceMotion { withAnimation(.easeInOut(duration: 0.6)) { artworkColor = color } }
                    else { artworkColor = color }
                })
                LinearGradient(colors: [.clear, .black.opacity(0.2), .black.opacity(0.92)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 7) {
                    Text("ÖNE ÇIKAN").font(.system(size: 10, weight: .black)).tracking(2).foregroundStyle(MWTheme.purple)
                    Text(item.title).font(.system(size: 29, weight: .heavy, design: .rounded)).lineLimit(2)
                    if let status = item.status { Text(status).font(.caption).foregroundStyle(.white.opacity(0.85)) }
                    Label("Seriyi aç", systemImage: "arrow.right").font(.caption.bold()).padding(.vertical, 8).padding(.horizontal, 12).background(.white.opacity(0.18), in: Capsule())
                }.padding(17)
            }.frame(height: 330).clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24).stroke(.white.opacity(0.08), lineWidth: 1))
                .shadow(color: MWTheme.purple.opacity(0.16), radius: 20, y: 10)
        }.buttonStyle(.plain).padding(.horizontal, 17)
    }

    private func shelf(_ title: String, subtitle: String, items: [SeriesCard]) -> some View {
        guard !items.isEmpty else { return AnyView(EmptyView()) }
        return AnyView(
        VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 19, weight: .bold, design: .rounded))
                Text(subtitle).font(.caption).foregroundStyle(MWTheme.muted)
            }.padding(.horizontal, 18)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(items) { item in
                        NavigationLink(value: item) {
                            VStack(alignment: .leading, spacing: 7) {
                                CoverView(path: item.coverUrl, width: 130)
                                Text(item.title).font(.caption.bold()).lineLimit(2).foregroundStyle(.white).frame(width: 130, alignment: .leading)
                                if let status = item.status { Text(status).font(.caption2).foregroundStyle(MWTheme.muted).lineLimit(1) }
                            }
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 17)
            }
        }
        )
    }

    private func errorCard(_ detail: String) -> some View {
        VStack(spacing: 13) {
            Image(systemName: "wifi.exclamationmark").font(.system(size: 29, weight: .medium)).foregroundStyle(MWTheme.purple)
            Text("Ana sayfa şu an yüklenemedi").font(.headline)
            Text(detail).font(.caption).foregroundStyle(MWTheme.muted).multilineTextAlignment(.center)
            Button { Task { await load() } } label: {
                Label("Yeniden dene", systemImage: "arrow.clockwise").font(.subheadline.bold()).padding(.horizontal, 16).padding(.vertical, 10)
            }.buttonStyle(.borderedProminent).tint(MWTheme.purple)
        }.frame(maxWidth: .infinity).padding(24)
            .background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(MWTheme.purple.opacity(0.2), lineWidth: 1))
            .padding(.horizontal, 18)
    }

    private func load() async {
        loading = data == nil; error = nil
        do { data = try await api.home(); catalogFallback = []; featuredIndex = 0 }
        catch {
            self.error = error.localizedDescription
            if data == nil, let result = try? await api.series() { catalogFallback = result.items }
        }
        loading = false
    }
}
