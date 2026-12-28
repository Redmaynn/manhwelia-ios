import SwiftUI

struct SavedLibraryView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var saved: [SeriesCard] = []
    @State private var history: [ReadingHistoryItem] = []
    @State private var error: String?
    @State private var selection = 0
    @State private var loading = false
    @AppStorage("mw-library-grid") private var grid = true
    @State private var search = ""
    @State private var sort = "A–Z"
    @State private var startedOnly = false

    private var filteredSaved: [SeriesCard] {
        let started = Set(history.map(\.seriesId))
        let matches = saved.filter { (!startedOnly || started.contains($0.id)) && (search.isEmpty || $0.title.localizedCaseInsensitiveContains(search)) }
        if sort == "Son okunan" {
            let positions = Dictionary(history.enumerated().map { ($0.element.seriesId, $0.offset) }, uniquingKeysWith: min)
            return matches.sorted { (positions[$0.id] ?? Int.max) < (positions[$1.id] ?? Int.max) }
        }
        return matches.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let notice=api.libraryNotice { Text(notice).font(.caption).foregroundStyle(.orange) }
                Picker("Kütüphane", selection: $selection) {
                    Text("Kaydedilenler (\(api.favoriteIDs.count))").tag(0)
                    Text("Geçmiş (\(history.count))").tag(1)
                }.pickerStyle(.segmented)
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundStyle(MWTheme.muted)
                    TextField("Kütüphanede ara", text: $search)
                    if !search.isEmpty { Button { search = "" } label: { Image(systemName: "xmark.circle.fill") } }
                }.padding(12).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                if selection == 0 {
                    HStack {
                        Menu {
                            Picker("Sırala", selection: $sort) { Text("A–Z").tag("A–Z"); Text("Son okunan").tag("Son okunan") }
                            Toggle("Okumaya başladıklarım", isOn: $startedOnly)
                        } label: { Label(sort, systemImage: "slider.horizontal.3").font(.subheadline) }
                        Spacer()
                        Button { grid.toggle() } label: { Image(systemName: grid ? "list.bullet" : "square.grid.2x2").frame(width: 44, height: 44) }
                            .accessibilityLabel(grid ? "Liste görünümü" : "Izgara görünümü")
                    }
                    if loading { ArtworkSkeleton().frame(height: 150) }
                    if let error { Text(error).font(.caption).foregroundStyle(MWTheme.muted); Button("Tekrar dene") { Task { await load() } } }
                    if saved.isEmpty && !loading && error == nil { emptyLibrary }
                    else if filteredSaved.isEmpty && !loading { Text("Filtreye uygun seri bulunamadı.").font(.subheadline).foregroundStyle(MWTheme.muted) }
                    if grid {
                      LazyVGrid(columns: [GridItem(.adaptive(minimum: 135), spacing: 14)], spacing: 18) {
                        ForEach(filteredSaved) { item in
                            NavigationLink(value: item) {
                                PosterTile(item: item)
                            }.buttonStyle(.plain)
                        }
                      }
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(filteredSaved) { item in
                                NavigationLink(value: item) {
                                    HStack(spacing: 12) {
                                        CoverView(path: item.coverUrl, width: 58)
                                        VStack(alignment: .leading, spacing: 6) {
                                            Text(item.title).font(.subheadline.bold()).lineLimit(2)
                                            if let last = history.first(where: { $0.seriesId == item.id }) {
                                                Text("Son okunan: \(last.chapterNumber.formatted())").font(.caption).foregroundStyle(MWTheme.muted)
                                                ProgressView(value: api.progressFraction(for: last.chapterId)).tint(MWTheme.mint)
                                            } else if let status = item.status { Text(status).font(.caption).foregroundStyle(MWTheme.muted) }
                                        }
                                        Spacer(minLength: 0)
                                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(MWTheme.muted)
                                    }.padding(8).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 10))
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                } else {
                    let matches = history.filter { search.isEmpty || $0.seriesTitle.localizedCaseInsensitiveContains(search) }
                    if history.isEmpty { emptyLibrary }
                    else if matches.isEmpty { Text("Aramana uygun kayıt yok.").font(.subheadline).foregroundStyle(MWTheme.muted) }
                    ForEach(matches) { item in
                        let series = SeriesCard(id: item.seriesId, slug: item.seriesSlug, title: item.seriesTitle, description: nil, type: nil, status: nil, coverUrl: item.coverUrl, bannerUrl: nil, ratingAvg: nil, ratingCount: nil, totalChapters: nil, genres: nil)
                        let chapter = Chapter(id: item.chapterId, seriesId: item.seriesId, chapterNumber: item.chapterNumber, title: item.chapterTitle, slug: item.chapterSlug, pageCount: 0, publishState: "published")
                        NavigationLink { ReaderView(series: series, chapter: chapter) } label: {
                            HStack(spacing: 13) {
                                CoverView(path: item.coverUrl, width: 66)
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(item.seriesTitle).font(.subheadline.bold()).lineLimit(2)
                                    Text("Bölüm \(item.chapterNumber.formatted())").font(.caption).foregroundStyle(MWTheme.muted)
                                    ProgressView(value: api.progressFraction(for: item.chapterId)).tint(MWTheme.purple)
                                    Text("Sayfa \(max(1, api.progress(for: item.chapterId))) · %\(Int(api.progressFraction(for: item.chapterId) * 100))").font(.caption2).foregroundStyle(MWTheme.muted)
                                }
                                Image(systemName: "play.circle.fill").font(.title).foregroundStyle(MWTheme.purple)
                            }.padding(10).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(18)
        }
        .background(MWTheme.backdrop.ignoresSafeArea())
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .navigationTitle("Kütüphane").navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(MWTheme.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .task(id: api.favoriteIDs) { await load() }
        .onChange(of:api.user?.id){_ in saved=[];history=[];Task{await load()}}
        .onChange(of:api.libraryRevision){_ in history=api.localHistory()}
        .onAppear { history = api.localHistory() }
        .refreshable { await api.syncLibrary();await load() }
    }

    private var emptyLibrary: some View {
        VStack(spacing: 12) {
            Image(systemName: selection == 0 ? "books.vertical.fill" : "clock.arrow.circlepath")
                .font(.system(size: 35, weight: .light)).foregroundStyle(MWTheme.purple)
                .frame(width: 76, height: 76).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 18))
            Text(selection == 0 ? "İlk serini kaydet" : "Okuma geçmişin boş").font(.headline)
            NavigationLink { CatalogView() } label: {
                Label("Serileri keşfet", systemImage: "safari").font(.subheadline.bold()).padding(12)
                    .background(MWTheme.accent, in: RoundedRectangle(cornerRadius: 10))
            }.buttonStyle(.plain)
        }.frame(maxWidth: .infinity).padding(20)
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
