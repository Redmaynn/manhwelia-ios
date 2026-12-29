import SwiftUI
import UIKit

struct ReaderView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    let series: SeriesCard
    let chapter: Chapter
    @AppStorage("mw_reader_layout") private var layout = "vertical"
    @AppStorage("mw_reader_direction") private var direction = "rtl"
    @AppStorage("mw_reader_auto_scroll") private var autoScroll = false
    @AppStorage("mw_reader_speed") private var autoScrollSpeed = 3.0
    @AppStorage("mw_reader_bg") private var bgChoice = "dark"
    @AppStorage("mw_reader_gap") private var pageGap = 0.0
    @State private var data: ReaderPayload?
    @State private var loading = true
    @State private var downloadLimited = false
    @State private var error: String?
    @State private var activeSlug = ""
    @State private var currentPage = 1
    @AppStorage("mw-reader-immersive") private var immersive = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var showControls = true
    @State private var showComments = false
    @State private var showSettings = false
    @State private var showChapters = false
    @State private var restoring = false
    @AppStorage("mw_reading_dim") private var dim = 0.0
    @State private var previewPage: Double?
    @State private var jumpID = UUID()
    @State private var bookmark = 0
    @State private var chapterFilter = ""
    @State private var appliedAccountSettings = false
    @AppStorage("mw-reader-keep-awake") private var keepAwake=true
    @AppStorage("mw-reader-auto-next") private var autoNext=false
    @AppStorage("mw-reader-zoom") private var zoom=1.0
    @State private var sortAscending=true
    @State private var loadedPages=Set<Int>()
    @State private var complete=false
    @State private var completing=false
    @State private var completionMessage:String?
    @State private var endVisible=false

    private var readerBackground: Color {
        switch bgChoice { case "black": return .black; case "paper": return Color(red: 0.93, green: 0.91, blue: 0.85); default: return MWTheme.background }
    }
    private var images: [ChapterImage] { data?.images ?? [] }

    var body: some View {
        ZStack {
            readerBackground.ignoresSafeArea()
            if loading {
                ProgressView("Bölüm yükleniyor…").tint(MWTheme.purple)
            } else if downloadLimited {
                VStack(spacing: 16) {
                    Image(systemName:"hourglass").font(MWType.large).foregroundStyle(MWTheme.gold)
                    Text("Görsel indirme sınırına ulaşıldı").font(MWType.card)
                    Text("Bölüm geçici olarak yüklenemiyor. Daha sonra tekrar dene.").font(MWType.body).foregroundStyle(MWTheme.muted)
                    Button("Tekrar dene") { restoring = layout == "vertical"; downloadLimited = false }.buttonStyle(.bordered)
                    Button("Geri dön") { dismiss() }
                }.multilineTextAlignment(.center).padding(24).frame(maxWidth:.infinity,maxHeight:.infinity).background(MWTheme.background)
            } else if let data {
                if layout == "vertical" { verticalReader(data) }
                else { pagedReader(data) }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "wifi.exclamationmark").font(MWType.large)
                    Text("Bölüm açılamadı").font(MWType.card)
                    Text(error ?? "Bölüm verisi bulunamadı.").multilineTextAlignment(.center).foregroundStyle(MWTheme.muted)
                    Button("Tekrar dene") { Task { await load(slug: activeSlug.isEmpty ? chapter.slug : activeSlug) } }.buttonStyle(.borderedProminent).tint(MWTheme.purple)
                }.padding(24)
            }
        }
        .overlay { Color.black.opacity(dim).allowsHitTesting(false) }
        .toolbar(showControls ? .visible : .hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showControls, let reader = data {
                VStack(spacing: 0) {
                    Divider()
                    readingStrip(reader).disabled(downloadLimited)
                    HStack(spacing: 4) {
                        Button { if layout=="vertical"{autoScroll.toggle()} } label: {Image(systemName:autoScroll ? "pause.circle.fill":"play.circle").frame(width:44,height:44)}.disabled(downloadLimited || layout != "vertical").accessibilityLabel("Otomatik kaydırma")
                        Button { openChapter(reader.prevChapter) } label: {
                            Image(systemName: "backward.end.fill").frame(width: 44,height: 44)
                        }.disabled(reader.prevChapter == nil).accessibilityLabel("Önceki bölüm")
                        Spacer()
                        Button { chapterFilter = ""; showChapters = true } label: {
                            Image(systemName:"list.bullet").frame(width:44,height:44).accessibilityLabel("Bölümler")
                        }
                        Spacer()
                        Text("\(currentPage) / \(images.count)").font(MWType.chapter.monospacedDigit())
                        Button { openChapter(reader.nextChapter) } label: {
                            Image(systemName: "forward.end.fill").frame(width: 44,height: 44)
                        }.disabled(reader.nextChapter == nil).accessibilityLabel("Sonraki bölüm")
                    }.padding(.horizontal,8)
                }.background(MWTheme.background)
            }
        }
        .sheet(isPresented: $showChapters) {
            NavigationStack {
                List((sortAscending ? (data?.allChapters ?? []) : Array((data?.allChapters ?? []).reversed())).filter {
                    chapterFilter.isEmpty || $0.chapterNumber.formatted().contains(chapterFilter) || $0.title.localizedCaseInsensitiveContains(chapterFilter)
                }) { target in
                    Button {
                        showChapters = false
                        if target.id != data?.chapter.id { openChapter(target) }
                    } label: {
                        HStack {
                            Text("Bölüm \(target.chapterNumber.formatted())")
                            Text(target.title).font(MWType.chapter).foregroundStyle(MWTheme.muted).lineLimit(1)
                            Spacer()
                            if target.id == data?.chapter.id { Image(systemName: "play.circle.fill").foregroundStyle(MWTheme.purple) }
                            else if api.isCompleted(target.id){Image(systemName:"checkmark.circle.fill").foregroundStyle(MWTheme.mint)}
                        }
                    }
                }.searchable(text: $chapterFilter,prompt: "Bölüm ara")
                .navigationTitle("Bölümler").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Kapat") { showChapters = false };Button{sortAscending.toggle()}label:{Image(systemName:"arrow.up.arrow.down")}.accessibilityLabel("Bölüm sırasını değiştir") }
            }.presentationDetents([.medium,.large])
        }
        .statusBarHidden(!showControls)
        .onAppear { showControls = !immersive }
        .animation(reduced ? nil : MWTheme.motion,value:showControls)
        .toolbarBackground(MWTheme.background, for: .navigationBar)
        .navigationTitle(data.map { "\($0.series.title) · Bölüm \($0.chapter.chapterNumber.formatted())" } ?? chapter.label)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { showComments = true } label: { Image(systemName: "text.bubble") }.accessibilityLabel("Yorumlar")

                Button { showSettings = true } label: { Image(systemName: "textformat.size") }.accessibilityLabel("Okuyucu ayarları")
            }
        }
        .sheet(isPresented: $showComments) { CommentsView(targetType: "chapter", targetId: data?.chapter.id ?? chapter.id) }
        .sheet(isPresented: $showSettings) {
            ReaderSettingsView(api: api, layout: $layout, direction: $direction, autoScroll: $autoScroll,
                               speed: $autoScrollSpeed, background: $bgChoice, gap: $pageGap, dim: $dim)
                .presentationDetents([.medium, .large])
        }
        .task(id: activeSlug) { await load(slug: activeSlug.isEmpty ? chapter.slug : activeSlug) }
        .task(id:"\(keepAwake)-\(phase)"){UIApplication.shared.isIdleTimerDisabled=keepAwake && phase == .active}
        .onDisappear{UIApplication.shared.isIdleTimerDisabled=false}
        .task(id: "\(data?.chapter.id ?? "")-\(currentPage)") {
            guard data != nil, !restoring else { return }
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            let nearby = images.filter { $0.pageOrder > currentPage && $0.pageOrder <= currentPage + 2 }.compactMap { api.url($0.url) }
            await ArtworkCache.shared.prefetchPublicPages(nearby)
        }
    }

    private func readingStrip(_ reader: ReaderPayload) -> some View {
        let page = Int(previewPage ?? Double(currentPage))
        let key = api.storageKey("bookmark-" + reader.chapter.id)
        return HStack(spacing: 12) {
            Menu {
                Button("Sayfa \(currentPage) için yer imi koy") {
                    bookmark = currentPage
                    UserDefaults.standard.set(bookmark, forKey: key)
                }
                if bookmark > 0 {
                    Button("Sayfa \(bookmark) konumuna git") { jump(to: bookmark) }
                    Button("Yer imini kaldır", role: .destructive) {
                        bookmark = 0
                        UserDefaults.standard.removeObject(forKey: key)
                    }
                }
            } label: {
                Image(systemName: bookmark > 0 ? "bookmark.fill" : "bookmark")
                    .foregroundStyle(MWTheme.mint).frame(width: 40, height: 44)
            }.accessibilityLabel("Yer imi")
            Slider(value: Binding(
                get: { previewPage ?? Double(currentPage) },
                set: { previewPage = $0 }
            ), in: 1...Double(max(2, images.count)), step: 1, onEditingChanged: { editing in
                if !editing, let target = previewPage {
                    previewPage = nil
                    jump(to: Int(target))
                }
            }).disabled(images.count < 2).tint(MWTheme.mint).accessibilityLabel("Sayfaya git")
            Text(previewPage == nil ? "\(100 * page / max(1, images.count))%" : "s. \(page)")
                .font(MWType.chapter.monospacedDigit()).frame(minWidth: 44)
        }.padding(.horizontal, 12)
    }

    private func jump(to page: Int) {
        guard !images.isEmpty else { return }
        restoring = layout == "vertical"
        scheduleProgress(page: min(images.count, max(1, page)), count: images.count)
        jumpID = UUID()
    }

    @ViewBuilder
    private func verticalReader(_ reader: ReaderPayload) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: CGFloat(pageGap)) {
                    ForEach(images) { page in
                        ReaderImage(url: api.url(page.url), page: page.pageOrder, active: abs(page.pageOrder - currentPage) <= 2,zoom:zoom, onLimit:{ if data?.chapter.id == reader.chapter.id && loadedPages.isEmpty { downloadLimited = true } }) {loadedPages.insert(page.pageOrder)}
                            .id(page.id)
                            .background(GeometryReader { box in
                                Color.clear.preference(key: PageFrames.self, value: [page.pageOrder: box.frame(in: .named("reading"))])
                            })
                    }
                    chapterEnd(reader).background(GeometryReader{box in Color.clear.preference(key:ReaderEndFrame.self,value:box.frame(in:.named("reading")))})
                }
                .padding(.bottom, 12)
                .background(ReadingAutoScroller(enabled:autoScroll && phase == .active && !restoring && !showSettings && !showComments && !showChapters && !endVisible,speed:autoScrollSpeed).frame(width:0,height:0))
            }
            .coordinateSpace(name: "reading")
            .onPreferenceChange(PageFrames.self) { frames in
                guard !restoring, let visible = frames.filter({ $0.value.maxY > 30 && $0.value.minY <= 30 }).keys.min() ?? frames.filter({ $0.value.minY >= 0 }).min(by: { $0.value.minY < $1.value.minY })?.key,
                      visible != currentPage else { return }
                scheduleProgress(page: visible, count: images.count)
            }
            .onPreferenceChange(ReaderEndFrame.self){frame in
                endVisible=frame.minY<UIScreen.main.bounds.height && frame.maxY>0
                if autoNext && endVisible && currentPage==images.count && loadedPages.contains(images.count) && !completing && !complete {Task{await finish(reader,advance:true)}}
            }
            .onTapGesture(count:2){zoom=zoom>1 ? 1:1.6}
            .onTapGesture { showControls.toggle() }
            .task(id: jumpID) {
                let target = currentPage
                restoring = true
                defer { restoring = false }
                if let page = images.first(where: { $0.pageOrder == target }) {
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    proxy.scrollTo(page.id, anchor: .top)
                    try? await Task.sleep(nanoseconds: 300_000_000)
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
                        ReaderImage(url: api.url(page.url), page: page.pageOrder, onLimit:{ if data?.chapter.id == reader.chapter.id && loadedPages.isEmpty { downloadLimited = true } }) {loadedPages.insert(page.pageOrder)}
                            .frame(width: geo.size.width / CGFloat(max(1, visible.count)), height: geo.size.height)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .onAppear { scheduleProgress(page: currentPage, count: images.count) }
            }.onTapGesture { showControls.toggle() }
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance: 32).onEnded { gesture in
                let delta = gesture.translation
                guard abs(delta.width) > abs(delta.height) * 1.5 else { return }
                let forward = direction == "rtl" ? delta.width > 0 : delta.width < 0
                stepPage(forward ? 1 : -1, reader: reader)
            })
            if showControls { pageControls(reader) }
            if showControls && currentPage+(layout=="double" ? 1:0)>=images.count && loadedPages.contains(images.count){chapterEnd(reader).padding(.bottom,4)}
        }
    }

    private func pageControls(_ reader: ReaderPayload) -> some View {
        HStack {
            Button { stepPage(-1, reader: reader) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 42) }
                .disabled(currentPage <= 1 && reader.prevChapter == nil)
            Spacer()
            Text("\(min(currentPage, max(1, images.count))) / \(images.count)").font(MWType.chapter.monospacedDigit())
            Spacer()
            Button { stepPage(1, reader: reader) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 42) }
                .disabled(currentPage + (layout == "double" ? 2 : 1) > images.count && reader.nextChapter == nil)
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(MWTheme.background)
    }

    private func stepPage(_ delta: Int, reader: ReaderPayload) {
        let amount = layout == "double" ? 2 : 1
        let next = currentPage + delta * amount
        if next < 1 && currentPage > 1 { scheduleProgress(page: 1, count: images.count); return }
        if next < 1 { openChapter(reader.prevChapter); return }
        if next > images.count { openChapter(reader.nextChapter); return }
        scheduleProgress(page: next, count: images.count)
    }

    private func openChapter(_ target: ChapterReference?) {
        guard let target else { return }
        currentPage = 1;loadedPages=[];complete=false;completionMessage=nil;endVisible=false
        data = nil
        loading = true
        activeSlug = target.slug
    }

    private func load(slug: String) async {
        loading = true; downloadLimited = false; error = nil
        do {
            if let saved = api.user?.readerSettings, !appliedAccountSettings {
                appliedAccountSettings = true
                layout = saved.mode
                direction = saved.direction
                autoScroll = saved.autoScroll
                autoScrollSpeed = Double(saved.autoScrollSpeed)
                pageGap = Double(saved.gap)
                bgChoice = saved.bgColor == "#000000" ? "black" : (saved.bgColor == "#F4F4F5" ? "paper" : "dark")
            }
            let response = try await api.reader(seriesSlug: series.slug, chapterSlug: slug)
            try Task.checkCancellation()
            previewPage = nil
            bookmark = UserDefaults.standard.integer(forKey:api.storageKey("bookmark-"+response.chapter.id))
            complete=api.isCompleted(response.chapter.id);loadedPages=[];endVisible=false
            if bookmark > response.images.count { bookmark = 0 }
            data = response
            restoring = layout == "vertical"
            scheduleProgress(page: min(images.count,max(1,response.savedProgress?.lastPage ?? 1)),count: images.count)
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        loading = false
    }

    private func chapterEnd(_ reader:ReaderPayload)->some View{
        VStack(spacing:12){
            Image(systemName: complete ? "checkmark.seal.fill" : "book.closed.fill").font(MWType.screen).foregroundStyle(MWTheme.mint)
            Text(reader.series.title).font(MWTheme.caption).foregroundStyle(MWTheme.muted).lineLimit(2)
            Text(complete ? "Bölüm tamamlandı":"Bölüm sonu").font(MWType.card)
            if let completionMessage{Text(completionMessage).font(MWType.chapter).foregroundStyle(.orange)}
            if !complete{Button(completing ? "Kaydediliyor…":"Okumayı tamamla"){Task{await finish(reader,advance:false)}}.buttonStyle(.borderedProminent).disabled(completing || !loadedPages.contains(images.count))}
            HStack{Button("Önceki bölüm"){openChapter(reader.prevChapter)}.disabled(reader.prevChapter==nil);Spacer();SaveButton(item:series);Spacer();Button("Sonraki bölüm"){openChapter(reader.nextChapter)}.disabled(reader.nextChapter==nil)}.font(MWType.button)
            if reader.nextChapter==nil{Text("Yayımlanmış başka bölüm yok.").font(MWType.chapter).foregroundStyle(MWTheme.muted)}
            Button("Seriye dön"){dismiss()}.font(MWType.chapter)
        }.padding(20).frame(maxWidth:.infinity).background(MWTheme.background)
    }
    private func finish(_ reader:ReaderPayload,advance:Bool) async{
        guard !completing,!complete,loadedPages.contains(images.count) else{return}
        completing=true;defer{completing=false}
        do{try await api.markCompleted(reader.chapter.id);complete=true;completionMessage=nil;if advance,let next=reader.nextChapter{openChapter(next)}}catch{completionMessage=error.localizedDescription}
    }

    private func scheduleProgress(page: Int, count: Int) {
        guard let id = data?.chapter.id else { return }
        currentPage = page
        api.saveProgress(seriesId:series.id,chapterId:id,page:page,pageCount:count)
    }
}

private struct ReaderEndFrame:PreferenceKey{static var defaultValue=CGRect(x:0,y:100000,width:0,height:0);static func reduce(value:inout CGRect,nextValue:()->CGRect){value=nextValue()}}

private struct PageFrames: PreferenceKey {
    static var defaultValue: [Int: CGRect] = [:]
    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

private struct ReaderImage: View {
    let url: URL?
    let page: Int
    var active = true
    var zoom=1.0
    var onLimit: () -> Void
    var onReady:()->Void = {}
    @State private var image: UIImage?
    @State private var aspect: CGFloat?
    @State private var failed = false
    @State private var limited = false
    @State private var retry = 0
    var body: some View {
        Group {
            if let image {
                if zoom > 1.01 {
                    GeometryReader { geo in
                        ScrollView(.horizontal, showsIndicators:false) {
                            Image(uiImage:image).resizable().scaledToFit()
                                .frame(width:geo.size.width * CGFloat(zoom))
                                .accessibilityLabel("Sayfa \(page)").accessibilityIdentifier("reader-page-\(page)")
                        }
                    }.aspectRatio(image.size.width / max(1,image.size.height) / CGFloat(zoom),contentMode:.fit)
                } else {
                    Image(uiImage:image).resizable().scaledToFit().frame(maxWidth:.infinity)
                        .accessibilityLabel("Sayfa \(page)").accessibilityIdentifier("reader-page-\(page)")
                }
            }
            else if failed || url == nil {
                VStack(spacing: 8) {
                    if limited {
                        Label("Görsel indirme sınırına ulaşıldı", systemImage:"hourglass").font(MWType.card)
                        Text("Sayfalar geçici olarak kullanılamıyor. Daha sonra tekrar dene.").font(MWType.body)
                    }
                    Button { retry += 1 } label: {
                        Label("Sayfa \(page) · Tekrar dene", systemImage:"arrow.clockwise").frame(minHeight:44)
                    }.disabled(url == nil)
                }.multilineTextAlignment(.center).padding(16).foregroundStyle(MWTheme.muted)
                    .frame(maxWidth:.infinity,minHeight:240).background(MWTheme.background)
            } else if let aspect { ArtworkSkeleton().aspectRatio(aspect, contentMode: .fit) }
            else { ArtworkSkeleton().frame(height: 300) }
        }
        .task(id: "\(url?.absoluteString ?? "")-\(retry)-\(active)") {
            image = nil
            failed = false
            limited = false
            if let url, aspect == nil { aspect = ArtworkCache.shared.aspectRatio(for: url) }
            guard active, let url else { return }
            do {
                let result = try await ArtworkCache.shared.image(from: url)
                if !Task.isCancelled {
                    if result.size.height > 0 { aspect = result.size.width / result.size.height }
                    image = result;onReady()
                }
            } catch ArtworkFailure.downloadLimit {
                if !Task.isCancelled { limited = true; failed = true; onLimit() }
            } catch { if !Task.isCancelled { failed = true } }
        }
        .onDisappear { image = nil }
    }
}

struct ReaderSettingsView: View {
    @AppStorage("mw-reader-immersive") private var immersive = false
    @Environment(\.dismiss) private var dismiss
    let api: ManhweliaAPI
    @Binding var layout: String
    @Binding var direction: String
    @Binding var autoScroll: Bool
    @Binding var speed: Double
    @Binding var background: String
    @Binding var gap: Double
    @Binding var dim: Double
    @AppStorage("mw-reader-keep-awake") private var keepAwake=true
    @AppStorage("mw-reader-auto-next") private var autoNext=false
    @AppStorage("mw-reader-zoom") private var zoom=1.0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                Picker("Okuma biçimi", selection: $layout) {
                    Text("Dikey kaydırma").tag("vertical")
                    Text("Tek sayfa").tag("single")
                    Text("Çift sayfa").tag("double")
                }
                if layout != "vertical" { Picker("Sayfa yönü", selection: $direction) { Text("Sağdan sola").tag("rtl"); Text("Soldan sağa").tag("ltr") } }
                } header: { Label("Sayfa düzeni",systemImage:"rectangle.split.2x1") }
                Section {
                if layout == "vertical" {
                    Toggle("Otomatik kaydırma", isOn: $autoScroll)
                    if autoScroll { VStack(alignment: .leading) { Text("Hız \(Int(speed))"); Slider(value: $speed, in: 1...7, step: 1) } }
                    VStack(alignment: .leading) { Text("Sayfa aralığı \(Int(gap))"); Slider(value: $gap, in: 0...20, step: 2) }
                }
                Toggle("Sonraki bölümü otomatik aç",isOn:$autoNext)
                } header: { Label("Hareket",systemImage:"arrow.up.and.down") }
                Section {
                Toggle("Tam ekranda aç",isOn:$immersive)
                VStack(alignment: .leading) {
                    Label("Karartma %\(Int(dim * 100))", systemImage: "moon.stars")
                    Slider(value: $dim, in: 0...0.65, step: 0.05).tint(MWTheme.purple)
                }
                Toggle("Ekranı açık tut",isOn:$keepAwake)
                if layout=="vertical"{VStack(alignment:.leading){Text("Yakınlaştırma %\(Int(zoom*100))");Slider(value:$zoom,in:1...2,step:0.1)}}
                Picker("Arka plan", selection: $background) { Text("Gece").tag("dark"); Text("Siyah").tag("black"); Text("Kâğıt").tag("paper") }
                } header: { Label("Ekran",systemImage:"sun.max") } footer: { Text("Kontrolleri açmak için sayfaya bir kez dokun.") }
            }
            .scrollContentBackground(.hidden).background(MWTheme.background)
            .font(MWType.body).textCase(nil).navigationTitle("Okuyucu ayarları").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Bitti") { dismiss() }.tint(MWTheme.purple) } }
        }.preferredColorScheme(.dark)
    }
}
