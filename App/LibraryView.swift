import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var payload: LibraryPayload?
    @State private var loading = false
    @State private var error: String?
    @State private var showCreateList = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Kütüphanem").font(.system(size: 27, weight: .bold, design: .rounded))
                if api.user == nil {
                    ContentMessage(title: "Giriş yap", detail: "Favorilerin ve okuma geçmişin hesabına bağlıdır.", symbol: "person.crop.circle")
                } else if loading && payload == nil {
                    ProgressView().tint(MWTheme.purple).frame(maxWidth: .infinity).padding(40)
                } else if let error {
                    ContentMessage(title: "Kütüphane açılamadı", detail: error, symbol: "wifi.exclamationmark")
                } else if let payload {
                    HStack {
                        sectionTitle("Okuma listelerim", count: payload.lists?.count ?? 0)
                        Button { showCreateList = true } label: { Image(systemName: "plus.circle.fill").font(.title3) }.tint(MWTheme.purple)
                    }
                    ForEach(payload.lists ?? []) { list in
                        NavigationLink { ReadingListView(list: list) } label: {
                            HStack { Image(systemName: "list.bullet.rectangle").foregroundStyle(MWTheme.purple).frame(width: 40, height: 40).background(MWTheme.background, in: RoundedRectangle(cornerRadius: 12)); VStack(alignment: .leading) { Text(list.name ?? "Okuma listesi").font(.subheadline.bold()).foregroundStyle(.white); Text("\(list.itemsCount ?? 0) seri").font(.caption).foregroundStyle(MWTheme.muted) }; Spacer(); Image(systemName: "chevron.right").foregroundStyle(MWTheme.muted) }
                                .padding(10).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 15))
                        }.buttonStyle(.plain)
                    }
                    sectionTitle("Favoriler", count: payload.favorites.count)
                    if payload.favorites.isEmpty { Text("Henüz favori serin yok.").foregroundStyle(MWTheme.muted) }
                    ForEach(payload.favorites) { favorite in
                        let series = SeriesCard(id: favorite.seriesId, slug: favorite.slug, title: favorite.title,
                                                description: nil, type: nil, status: nil, coverUrl: favorite.coverUrl,
                                                bannerUrl: nil, ratingAvg: favorite.ratingAvg, ratingCount: nil,
                                                totalChapters: favorite.totalChapters, genres: nil)
                        NavigationLink(value: series) {
                            HStack(spacing: 12) {
                                CoverView(path: favorite.coverUrl, width: 62)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(favorite.title).font(.subheadline.bold()).foregroundStyle(.white).lineLimit(2)
                                    Text(favorite.status.replacingOccurrences(of: "_", with: " ").capitalized).font(.caption).foregroundStyle(MWTheme.muted)
                                }
                                Spacer(); Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(MWTheme.muted)
                            }.padding(10).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 15))
                        }.buttonStyle(.plain)
                    }
                    sectionTitle("Son okudukların", count: payload.history.count).padding(.top, 10)
                    if payload.history.isEmpty { Text("Okuma geçmişin burada görünecek.").foregroundStyle(MWTheme.muted) }
                    ForEach(payload.history) { item in
                        let series = SeriesCard(id: item.seriesId, slug: item.seriesSlug, title: item.seriesTitle,
                                                description: nil, type: nil, status: nil, coverUrl: item.coverUrl,
                                                bannerUrl: nil, ratingAvg: nil, ratingCount: nil,
                                                totalChapters: nil, genres: nil)
                        let chapter = Chapter(id: item.chapterId, seriesId: item.seriesId, chapterNumber: item.chapterNumber,
                                              title: item.chapterTitle, slug: item.chapterSlug, pageCount: 0, publishState: "published")
                        NavigationLink { ReaderView(series: series, chapter: chapter) } label: {
                            HStack(spacing: 12) {
                                CoverView(path: item.coverUrl, width: 54)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.seriesTitle).font(.subheadline.bold()).foregroundStyle(.white).lineLimit(1)
                                    Text(item.chapterTitle.isEmpty ? "Bölüm \(item.chapterNumber.formatted())" : item.chapterTitle)
                                        .font(.caption).foregroundStyle(MWTheme.muted).lineLimit(1)
                                }; Spacer(); Image(systemName: "play.fill").font(.caption).foregroundStyle(MWTheme.purple)
                            }.padding(9).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 15))
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(18)
        }
        .background(MWTheme.background.ignoresSafeArea())
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .refreshable { await load() }
        .sheet(isPresented: $showCreateList) { CreateListView { await load() } }
        .task(id: api.user?.id) { if api.user != nil { await load() } else { payload = nil } }
    }

    private func sectionTitle(_ title: String, count: Int) -> some View {
        HStack { Text(title).font(.title3.bold()); Spacer(); Text("\(count)").font(.caption.bold()).foregroundStyle(MWTheme.purple) }
    }

    private func load() async {
        guard api.user != nil else { return }
        loading = true; error = nil
        do { payload = try await api.library() } catch { self.error = error.localizedDescription }
        loading = false
    }
}

private struct CreateListView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var detail = ""
    @State private var isPublic = true
    @State private var busy = false
    @State private var error: String?
    let onCreated: () async -> Void

    var body: some View {
        NavigationStack {
            Form {
                TextField("Liste adı", text: $name)
                TextField("Açıklama", text: $detail, axis: .vertical).lineLimit(3...6)
                Toggle("Herkese açık", isOn: $isPublic)
                if let error { Text(error).foregroundStyle(.orange) }
                Button("Liste oluştur") {
                    Task {
                        busy = true
                        do { try await ManhweliaAPI.shared.createReadingList(name: name, description: detail, isPublic: isPublic); await onCreated(); dismiss() }
                        catch { self.error = error.localizedDescription }
                        busy = false
                    }
                }.disabled(busy || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .scrollContentBackground(.hidden).background(MWTheme.background)
            .navigationTitle("Yeni liste")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Kapat") { dismiss() }.tint(MWTheme.purple) } }
        }.preferredColorScheme(.dark)
    }
}

private struct ReadingListView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let list: ReadingList
    @State private var detail: ReadingListDetail?
    @State private var error: String?
    @State private var deleting = false
    @State private var confirmDelete = false

    var body: some View {
        List {
            if let detail {
                ForEach(detail.items) { series in
                    NavigationLink(value: series) {
                        HStack(spacing: 12) { CoverView(path: series.coverUrl, width: 56); Text(series.title).font(.subheadline.bold()).foregroundStyle(.primary).lineLimit(2) }
                    }
                }
                if detail.items.isEmpty { Text("Bu listede seri yok.").foregroundStyle(.secondary) }
            } else if let error { Text(error).foregroundStyle(.orange) } else { ProgressView().listRowBackground(Color.clear) }
        }
        .scrollContentBackground(.hidden).background(MWTheme.background)
        .navigationTitle(list.name ?? "Okuma listesi")
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .toolbar {
            if api.user?.id != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) { confirmDelete = true } label: {
                        if deleting { ProgressView() } else { Image(systemName: "trash") }
                    }.disabled(deleting)
                }
            }
        }
        .confirmationDialog("Bu okuma listesini silmek istiyor musun?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Listeyi sil", role: .destructive) {
                Task {
                    deleting = true; error = nil
                    do { try await api.deleteReadingList(id: list.id); detail = nil; error = "Liste silindi." }
                    catch { self.error = error.localizedDescription }
                    deleting = false
                }
            }
        }
        .task { do { detail = try await api.readingList(id: list.id) } catch { self.error = error.localizedDescription } }
    }
}

private struct ContentMessage: View {
    let title: String
    let detail: String
    let symbol: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 32)).foregroundStyle(MWTheme.purple)
            Text(title).font(.headline)
            Text(detail).font(.subheadline).foregroundStyle(MWTheme.muted).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity).padding(25).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 18))
    }
}
