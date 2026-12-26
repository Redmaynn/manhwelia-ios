import SwiftUI

struct ReaderView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let series: SeriesCard
    let chapter: Chapter
    @State private var data: ReaderPayload?
    @State private var loading = true
    @State private var error: String?
    @State private var showControls = true
    @State private var showComments = false
    @State private var saveTask: Task<Void, Never>?

    var body: some View {
        ZStack(alignment: .top) {
            MWTheme.background.ignoresSafeArea()
            if loading { ProgressView("Bölüm yükleniyor…").tint(MWTheme.purple) }
            else if let data {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(data.images.sorted { $0.pageOrder < $1.pageOrder }) { page in
                                AsyncImage(url: api.url(page.url)) { phase in
                                    if case .success(let image) = phase { image.resizable().scaledToFit() }
                                    else if case .failure = phase {
                                        VStack(spacing: 8) { Image(systemName: "arrow.clockwise"); Text("Sayfa yüklenemedi") }
                                            .foregroundStyle(MWTheme.muted).frame(maxWidth: .infinity).frame(height: 240)
                                    } else { ProgressView().tint(MWTheme.purple).frame(maxWidth: .infinity).frame(height: 240) }
                                }
                                .id(page.id)
                                .accessibilityLabel("Sayfa \(page.pageOrder)")
                                .onAppear { scheduleProgress(page: page.pageOrder, count: data.images.count) }
                            }
                        }
                    }
                    .overlay(alignment: .top) {
                        if showControls {
                            HStack { Text(series.title).lineLimit(1); Spacer(); Text("\(data.chapter.pageCount) sayfa") }
                                .font(.caption.bold()).padding(13).background(.ultraThinMaterial, in: Capsule()).padding(.top, 7)
                        }
                    }
                    .onTapGesture { withAnimation(.easeInOut(duration: 0.2)) { showControls.toggle() } }
                    .task(id: data.savedProgress?.lastPage) {
                        guard let page = data.savedProgress?.lastPage, page > 1,
                              let image = data.images.first(where: { $0.pageOrder == page }) else { return }
                        try? await Task.sleep(nanoseconds: 350_000_000)
                        proxy.scrollTo(image.id, anchor: .top)
                    }
                }
            } else if let error {
                VStack(spacing: 10) { Image(systemName: "wifi.exclamationmark").font(.largeTitle); Text("Bölüm açılamadı").font(.headline); Text(error).multilineTextAlignment(.center).foregroundStyle(MWTheme.muted) }
                    .padding(24)
            }
        }
        .toolbar(showControls ? .visible : .hidden, for: .navigationBar)
        .toolbarBackground(MWTheme.background, for: .navigationBar)
        .navigationTitle(chapter.label).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showComments = true } label: { Image(systemName: "text.bubble") }.tint(MWTheme.purple)
            }
        }
        .sheet(isPresented: $showComments) { CommentsView(targetType: "chapter", targetId: chapter.id) }
        .task { await load() }
    }

    private func load() async {
        do { data = try await api.reader(seriesSlug: series.slug, chapterSlug: chapter.slug) }
        catch { self.error = error.localizedDescription }
        loading = false
    }

    private func scheduleProgress(page: Int, count: Int) {
        guard api.user != nil else { return }
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            if !Task.isCancelled { await api.saveProgress(seriesId: series.id, chapterId: chapter.id, page: page, pageCount: count) }
        }
    }
}
