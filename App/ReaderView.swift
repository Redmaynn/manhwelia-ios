import SwiftUI
import UIKit

struct ReaderView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let series: SeriesCard
    let chapter: Chapter
    @AppStorage("mw_reader_layout") private var layout = "vertical"
    @AppStorage("mw_reader_direction") private var direction = "rtl"
    @AppStorage("mw_reader_auto_scroll") private var autoScroll = false
    @AppStorage("mw_reader_speed") private var autoScrollSpeed = 3.0
    @AppStorage("mw_reader_bg") private var bgChoice = "dark"
    @AppStorage("mw_reader_gap") private var pageGap = 2.0
    @State private var data: ReaderPayload?
    @State private var loading = true
    @State private var error: String?
    @State private var activeSlug = ""
    @State private var currentPage = 1
    @State private var showControls = true
    @State private var showComments = false
    @State private var showSettings = false
    @State private var saveTask: Task<Void, Never>?

    private var readerBackground: Color {
        switch bgChoice { case "black": return .black; case "paper": return Color(red: 0.93, green: 0.91, blue: 0.85); default: return MWTheme.background }
    }
    private var images: [ChapterImage] { (data?.images ?? []).sorted { $0.pageOrder < $1.pageOrder } }

    var body: some View {
        ZStack {
            readerBackground.ignoresSafeArea()
            if loading {
                ProgressView("Bölüm yükleniyor…").tint(MWTheme.purple)
            } else if let data {
                if layout == "vertical" { verticalReader(data) }
                else { pagedReader(data) }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "wifi.exclamationmark").font(.largeTitle)
                    Text("Bölüm açılamadı").font(.headline)
                    Text(error ?? "Bölüm verisi bulunamadı.").multilineTextAlignment(.center).foregroundStyle(MWTheme.muted)
                    Button("Yeniden dene") { Task { await load(slug: activeSlug.isEmpty ? chapter.slug : activeSlug) } }.buttonStyle(.borderedProminent).tint(MWTheme.purple)
                }.padding(24)
            }
        }
        .toolbar(showControls ? .visible : .hidden, for: .navigationBar)
        .toolbar(showControls ? .visible : .hidden, for: .tabBar)
        .statusBarHidden(!showControls)
        .toolbarBackground(MWTheme.background, for: .navigationBar)
        .navigationTitle(data.map { "Bölüm \($0.chapter.chapterNumber.formatted())" } ?? chapter.label)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if data?.prevChapter != nil {
                    Button { openChapter(data?.prevChapter) } label: { Image(systemName: "chevron.left") }.accessibilityLabel("Önceki bölüm")
                }
                if data?.nextChapter != nil {
                    Button { openChapter(data?.nextChapter) } label: { Image(systemName: "chevron.right") }.accessibilityLabel("Sonraki bölüm")
                }
                Button { showComments = true } label: { Image(systemName: "text.bubble") }.accessibilityLabel("Yorumlar")
                Button { showSettings = true } label: { Image(systemName: "textformat.size") }.accessibilityLabel("Okuyucu ayarları")
            }
        }
        .sheet(isPresented: $showComments) { CommentsView(targetType: "chapter", targetId: data?.chapter.id ?? chapter.id) }
        .sheet(isPresented: $showSettings) {
            ReaderSettingsView(api: api, layout: $layout, direction: $direction, autoScroll: $autoScroll,
                               speed: $autoScrollSpeed, background: $bgChoice, gap: $pageGap)
                .presentationDetents([.medium])
        }
        .task(id: activeSlug) { await load(slug: activeSlug.isEmpty ? chapter.slug : activeSlug) }
    }

    @ViewBuilder
    private func verticalReader(_ reader: ReaderPayload) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: CGFloat(pageGap)) {
                    ForEach(images) { page in
                        ReaderImage(url: api.url(page.url), page: page.pageOrder)
                            .id(page.id)
                            .onAppear { scheduleProgress(page: page.pageOrder, count: images.count) }
                    }
                    if let next = reader.nextChapter {
                        Button { openChapter(next) } label: {
                            Label("Sonraki bölüm", systemImage: "arrow.right").font(.headline).frame(maxWidth: .infinity).padding()
                        }.buttonStyle(.borderedProminent).tint(MWTheme.purple).padding(20)
                    }
                }
                .padding(.bottom, 12)
            }
            .overlay(alignment: .top) {
                if showControls {
                    HStack { Text(series.title).lineLimit(1); Spacer(); Text("\(currentPage) / \(images.count)") }
                        .font(.caption.bold()).padding(12).background(.ultraThinMaterial, in: Capsule()).padding(.top, 7)
                }
            }
            .onTapGesture { showControls.toggle() }
            .task(id: reader.savedProgress?.lastPage) {
                if let target = reader.savedProgress?.lastPage, target > 1,
                   let image = images.first(where: { $0.pageOrder == target }) {
                    try? await Task.sleep(nanoseconds: 350_000_000)
                    proxy.scrollTo(image.id, anchor: .top)
                }
            }
            .task(id: autoScroll) {
                guard autoScroll else { return }
                while !Task.isCancelled {
                    let delay = UInt64(max(1.0, 8.0 - autoScrollSpeed) * 1_000_000_000)
                    try? await Task.sleep(nanoseconds: delay)
                    if Task.isCancelled { break }
                    let next = min(images.count, max(currentPage + 1, 1))
                    if let target = images.first(where: { $0.pageOrder == next }) { withAnimation(.linear(duration: 0.4)) { proxy.scrollTo(target.id, anchor: .top) } }
                }
            }
        }
    }

    private func pagedReader(_ reader: ReaderPayload) -> some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                let start = max(0, min(images.count - 1, currentPage - 1))
                let count = layout == "double" ? 2 : 1
                let visible = Array(images.dropFirst(start).prefix(count))
                let ordered = direction == "rtl" ? Array(visible.reversed()) : visible
                HStack(spacing: 0) {
                    ForEach(ordered) { page in
                        ReaderImage(url: api.url(page.url), page: page.pageOrder)
                            .frame(width: geo.size.width / CGFloat(max(1, visible.count)), height: geo.size.height)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .onAppear { scheduleProgress(page: currentPage, count: images.count) }
            }
            pageControls(reader)
        }
        .onTapGesture { showControls.toggle() }
    }

    private func pageControls(_ reader: ReaderPayload) -> some View {
        HStack {
            Button { stepPage(-1, reader: reader) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 42) }
                .disabled(currentPage <= 1 && reader.prevChapter == nil)
            Spacer()
            Text("\(min(currentPage, max(1, images.count))) / \(images.count)").font(.caption.monospacedDigit().bold())
            Spacer()
            Button { stepPage(1, reader: reader) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 42) }
                .disabled(currentPage >= images.count && reader.nextChapter == nil)
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(.ultraThinMaterial)
    }

    private func stepPage(_ delta: Int, reader: ReaderPayload) {
        let amount = layout == "double" ? 2 : 1
        let next = currentPage + delta * amount
        if next < 1 { openChapter(reader.prevChapter); return }
        if next > images.count { openChapter(reader.nextChapter); return }
        currentPage = next
        Task { await api.saveProgress(seriesId: series.id, chapterId: reader.chapter.id, page: next, pageCount: images.count) }
    }

    private func openChapter(_ target: ChapterReference?) {
        guard let target else { return }
        currentPage = 1
        data = nil
        loading = true
        activeSlug = target.slug
    }

    private func load(slug: String) async {
        loading = true; error = nil
        do {
            if let saved = api.user?.readerSettings, data == nil {
                layout = saved.mode
                direction = saved.direction
                autoScroll = saved.autoScroll
                autoScrollSpeed = Double(saved.autoScrollSpeed)
                pageGap = Double(saved.gap)
                bgChoice = saved.bgColor == "#000000" ? "black" : (saved.bgColor == "#F4F4F5" ? "paper" : "dark")
            }
            let response = try await api.reader(seriesSlug: series.slug, chapterSlug: slug)
            data = response
            currentPage = max(1, response.savedProgress?.lastPage ?? 1)
        } catch { self.error = error.localizedDescription }
        loading = false
    }

    private func scheduleProgress(page: Int, count: Int) {
        guard let id = data?.chapter.id else { return }
        currentPage = page
        UserDefaults.standard.set(page, forKey: "mw-page-\(id)")
        UserDefaults.standard.set(count, forKey: "mw-count-\(id)")
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            if !Task.isCancelled { await api.saveProgress(seriesId: series.id, chapterId: id, page: page, pageCount: count) }
        }
    }
}

private struct ReaderImage: View {
    let url: URL?
    let page: Int
    @State private var image: UIImage?
    @State private var failed = false
    @State private var retry = 0
    var body: some View {
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFit() }
            else if failed || url == nil {
                Button { retry += 1 } label: {
                    Label("Sayfa \(page) · Yeniden dene", systemImage: "arrow.clockwise")
                }.foregroundStyle(MWTheme.muted).frame(maxWidth: .infinity).frame(minHeight: 240)
            } else { ArtworkSkeleton().frame(height: 300) }
        }
        .task(id: "\(url?.absoluteString ?? "")-\(retry)") {
            image = nil
            failed = false
            guard let url else { return }
            do {
                let result = try await ArtworkCache.shared.image(from: url)
                if !Task.isCancelled { image = result }
            } catch { if !Task.isCancelled { failed = true } }
        }
    }
}

private struct ReaderSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    let api: ManhweliaAPI
    @Binding var layout: String
    @Binding var direction: String
    @Binding var autoScroll: Bool
    @Binding var speed: Double
    @Binding var background: String
    @Binding var gap: Double

    var body: some View {
        NavigationStack {
            Form {
                Picker("Okuma biçimi", selection: $layout) {
                    Text("Dikey kaydırma").tag("vertical")
                    Text("Tek sayfa").tag("single")
                    Text("Çift sayfa").tag("double")
                }
                if layout != "vertical" { Picker("Sayfa yönü", selection: $direction) { Text("Sağdan sola").tag("rtl"); Text("Soldan sağa").tag("ltr") } }
                if layout == "vertical" {
                    Toggle("Otomatik kaydırma", isOn: $autoScroll)
                    if autoScroll { VStack(alignment: .leading) { Text("Hız \(Int(speed))"); Slider(value: $speed, in: 1...7, step: 1) } }
                    VStack(alignment: .leading) { Text("Sayfa aralığı \(Int(gap))"); Slider(value: $gap, in: 0...20, step: 2) }
                }
                Picker("Arka plan", selection: $background) { Text("Koyu mor").tag("dark"); Text("Siyah").tag("black"); Text("Kâğıt").tag("paper") }
            }
            .scrollContentBackground(.hidden).background(MWTheme.background)
            .navigationTitle("Okuyucu ayarları")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Bitti") { dismiss() }.tint(MWTheme.purple) } }
            .onDisappear {
                guard api.user != nil else { return }
                let bg = background == "black" ? "#000000" : (background == "paper" ? "#F4F4F5" : "#0B0812")
                let settings = ReaderPreferences(mode: layout, direction: direction, imageWidth: 100, zoom: 100,
                                                 brightness: 100, gap: Int(gap), bgColor: bg, autoScroll: autoScroll,
                                                 autoScrollSpeed: Int(speed), preloadCount: 3)
                Task { try? await api.saveReaderSettings(settings) }
            }
        }.preferredColorScheme(.dark)
    }
}
