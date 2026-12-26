import SwiftUI

struct SeriesDetailView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let series: SeriesCard
    @State private var detail: SeriesDetail?
    @State private var loading = true
    @State private var error: String?
    @State private var ascending = false
    @State private var ratingBusy = false
    @State private var showComments = false
    @State private var showLists = false
    @State private var chapterQuery = ""
    private var chapters: [Chapter] { (detail?.chapters ?? []).sorted { ascending ? $0.chapterNumber < $1.chapterNumber : $0.chapterNumber > $1.chapterNumber } }
    private var filteredChapters: [Chapter] {
        let query = chapterQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return query.isEmpty ? chapters : chapters.filter { $0.label.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                hero
                VStack(alignment: .leading, spacing: 8) {
                    Text(series.title).font(.system(size: 27, weight: .bold, design: .rounded))
                    HStack(spacing: 13) {
                        Label(series.displayRating, systemImage: "star.fill").foregroundStyle(.yellow)
                        Text("\(series.totalChapters ?? chapters.count) bölüm").foregroundStyle(MWTheme.muted)
                        if let status = series.status { Text(status.capitalized).foregroundStyle(MWTheme.muted) }
                    }.font(.caption.weight(.medium))
                    if let description = detail?.series.description ?? series.description, !description.isEmpty { Text(description).font(.subheadline).foregroundStyle(MWTheme.muted) }
                    if let first = chapters.min(by: { $0.chapterNumber < $1.chapterNumber }) {
                        NavigationLink {
                            ReaderView(series: detail?.series ?? series, chapter: first)
                        } label: {
                            Label("Okumaya başla", systemImage: "book.fill")
                                .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                                .background(MWTheme.purple, in: RoundedRectangle(cornerRadius: 16))
                                .foregroundStyle(.black)
                        }.buttonStyle(.plain)
                    }
                    if api.user != nil {
                        HStack(spacing: 6) {
                            Button {
                                Task { await toggleFavorite() }
                            } label: {
                                Label(detail?.userState?.favorite?.isFavorite == true ? "Kütüphanede" : "Kütüphaneme ekle",
                                      systemImage: detail?.userState?.favorite?.isFavorite == true ? "heart.fill" : "heart")
                            }.buttonStyle(.borderedProminent).tint(MWTheme.purple)
                            Menu("Puan ver") {
                                ForEach(1...5, id: \.self) { score in
                                    Button("\(score) / 5 yıldız") { Task { await rate(score) } }
                                }
                            }.buttonStyle(.bordered)
                            Button { showLists = true } label: { Image(systemName: "list.bullet.rectangle") }
                                .buttonStyle(.bordered).tint(MWTheme.purple).accessibilityLabel("Okuma listesine ekle")
                        }.disabled(ratingBusy)
                    }
                    Button { showComments = true } label: { Label("Seri yorumları", systemImage: "text.bubble") }
                        .buttonStyle(.bordered).tint(MWTheme.purple)
                }
                HStack {
                    Text("Bölümler").font(.title3.bold()); Spacer()
                    Button { ascending.toggle() } label: { Label("Sıralama", systemImage: "arrow.up.arrow.down").font(.caption.bold()) }.tint(MWTheme.purple)
                }
                if loading { ProgressView().tint(MWTheme.purple).frame(maxWidth: .infinity).padding(30) }
                if let error {
                    Text(error).foregroundStyle(.orange)
                    Button("Yeniden dene") { Task { await load() } }.buttonStyle(.bordered)
                }
                if !chapters.isEmpty {
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(MWTheme.muted)
                        TextField("Bölüm ara", text: $chapterQuery)
                    }.padding(13).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 14))
                }
                LazyVStack(spacing: 9) {
                    ForEach(filteredChapters) { chapter in
                        NavigationLink { ReaderView(series: series, chapter: chapter) } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "book.closed").foregroundStyle(MWTheme.purple).frame(width: 40, height: 40).background(MWTheme.background, in: RoundedRectangle(cornerRadius: 12))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(chapter.label).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                                    Text("\(chapter.pageCount) sayfa").font(.caption).foregroundStyle(MWTheme.muted)
                                }
                                Spacer(); Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(MWTheme.muted)
                            }.padding(11).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 15))
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(18)
        }
        .background(MWTheme.background.ignoresSafeArea())
        .toolbarBackground(MWTheme.background, for: .navigationBar)
        .sheet(isPresented: $showComments) { CommentsView(targetType: "series", targetId: series.id) }
        .sheet(isPresented: $showLists) { AddToListView(series: series) }
        .task { await load() }
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            if let path = series.bannerUrl ?? series.coverUrl, let url = api.url(path) {
                AsyncImage(url: url) { phase in if case .success(let image) = phase { image.resizable().scaledToFill() } else { MWTheme.surface } }
                    .frame(height: 210).clipped()
            } else { MWTheme.surface.frame(height: 210) }
            LinearGradient(colors: [.clear, MWTheme.background], startPoint: .center, endPoint: .bottom).frame(height: 210)
            HStack(alignment: .bottom, spacing: 14) {
                CoverView(path: series.coverUrl, width: 105).shadow(color: .black.opacity(0.4), radius: 12, y: 6)
                VStack(alignment: .leading) { Text("MANHWELIA SERİSİ").font(.system(size: 10, weight: .black)).tracking(2).foregroundStyle(MWTheme.purple); Spacer(minLength: 0) }.padding(.bottom, 6)
            }.padding(14)
        }.clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func load() async {
        do { detail = try await api.detail(slug: series.slug) } catch { self.error = error.localizedDescription }
        loading = false
    }

    private func toggleFavorite() async {
        ratingBusy = true
        do {
            try await api.setFavorite(seriesId: series.id, isFavorite: detail?.userState?.favorite?.isFavorite != true)
            detail = try await api.detail(slug: series.slug)
        } catch { self.error = error.localizedDescription }
        ratingBusy = false
    }

    private func rate(_ score: Int) async {
        ratingBusy = true
        do {
            try await api.rate(seriesId: series.id, score: score)
            detail = try await api.detail(slug: series.slug)
        } catch { self.error = error.localizedDescription }
        ratingBusy = false
    }
}

private struct AddToListView: View {
    @Environment(\.dismiss) private var dismiss
    let series: SeriesCard
    @State private var lists: [ReadingList] = []
    @State private var error: String?
    @State private var busyId: String?

    var body: some View {
        NavigationStack {
            List {
                ForEach(lists) { list in
                    Button {
                        Task {
                            busyId = list.id; error = nil
                            do { try await ManhweliaAPI.shared.addSeriesToList(listId: list.id, seriesId: series.id); dismiss() }
                            catch { self.error = error.localizedDescription }
                            busyId = nil
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading) { Text(list.name ?? "Okuma listesi").font(.subheadline.bold()); Text("\(list.itemsCount ?? 0) seri").font(.caption).foregroundStyle(MWTheme.muted) }
                            Spacer(); if busyId == list.id { ProgressView() } else { Image(systemName: "plus.circle.fill").foregroundStyle(MWTheme.purple) }
                        }
                    }.foregroundStyle(.primary).disabled(busyId != nil)
                }
                if let error { Text(error).foregroundStyle(.orange) }
                if lists.isEmpty { Text("Önce Kütüphane sekmesinden bir liste oluştur.").foregroundStyle(.secondary) }
            }
            .scrollContentBackground(.hidden).background(MWTheme.background)
            .navigationTitle("Listeye ekle")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Kapat") { dismiss() }.tint(MWTheme.purple) } }
            .task {
                do {
                    let library = try await ManhweliaAPI.shared.library()
                    lists = library.lists ?? []
                } catch { self.error = error.localizedDescription }
            }
        }.preferredColorScheme(.dark)
    }
}
