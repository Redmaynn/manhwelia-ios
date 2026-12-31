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
    @State private var stream:[ReaderPayload]=[]
    @State private var fetchingNext=false
    @State private var streamError:String?
    @State private var revealedChapterEnds=Set<String>()
    @State private var readyStreamPages=Set<Int>()
    @State private var streamIdentity=UUID()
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
    @State private var zoomed=false
    @AppStorage("mw_reading_dim") private var dim = 0.0
    @State private var previewPage: Double?
    @State private var jumpID = UUID()
    @State private var bookmark = 0
    @State private var chapterFilter = ""
    @State private var appliedAccountSettings = false
    @AppStorage("mw-reader-keep-awake") private var keepAwake=true
    @AppStorage("mw-reader-auto-complete") private var autoNext=false
    @AppStorage("mw-inline-comments") private var inlineComments=true
    @AppStorage("mw-reader-auto-next") private var continuous=true
    @AppStorage("mw-double-zoom") private var magnification=2.5
    @AppStorage("mw-double-tap") private var doubleTap=true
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
                    Button("Tekrar dene") { downloadLimited = false }.buttonStyle(.bordered)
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
                    }.accessibilityIdentifier("reader-chapter-"+target.id)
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
            ToolbarItem(placement:.principal){
                if let data{
                    Button{showChapters=true}label:{
                        VStack(spacing:1){
                            Text(data.series.title).font(MWType.chapter).lineLimit(1).foregroundStyle(MWTheme.muted)
                            HStack(spacing:5){Text("Bölüm "+data.chapter.chapterNumber.formatted());Image(systemName:"chevron.down").font(MWType.chapter)}.font(MWType.button).lineLimit(1).foregroundStyle(MWTheme.ink)
                        }
                    }.accessibilityIdentifier("active-chapter-"+data.chapter.id)
                }
            }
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
        .onChange(of:layout){_ in resetStream()}
        .onChange(of:continuous){_ in resetStream()}
        .onChange(of:direction){_ in zoomed=false}
        .onChange(of:loadedPages){_ in checkEnd()}
    }

    private func resetStream(){
        zoomed=false;endVisible=false;streamIdentity=UUID();fetchingNext=false;streamError=nil;revealedChapterEnds=[];readyStreamPages=[]
        if let data {stream=[data]}
    }

    private func checkEnd(){
        if let reader=data,autoNext,endVisible,loadedPages.contains(images.count),!complete,!completing {
            Task{await finish(reader,advance:false)}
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
            }).disabled(images.count < 2).tint(MWTheme.purple).accessibilityLabel("Sayfaya git")
            Text(previewPage == nil ? "%\(Int((100 * Double(page) / Double(max(1,images.count))).rounded()))" : "s. \(page)")
                .font(MWType.chapter.monospacedDigit()).frame(minWidth: 44)
        }.padding(.horizontal, 12)
    }

    private func jump(to page: Int) {
        guard !images.isEmpty else { return }
        zoomed=false
        scheduleProgress(page: min(images.count, max(1, page)), count: images.count)
        jumpID = UUID()
    }

    private func verticalReader(_ reader:ReaderPayload)->some View{
        if continuous { return AnyView(continuousReader(reader)) }
        let running=autoScroll && phase == .active && !showSettings && !showComments && !showChapters && !endVisible
        return AnyView(ChapterCanvas(urls:reader.images.map{api.url($0.url)},page:currentPage,jump:jumpID,
            key:api.storageKey("position-"+reader.chapter.id),vertical:true,gap:CGFloat(pageGap),
            speed:running ? autoScrollSpeed:0,doubleTap:doubleTap,magnification:magnification,
            zoomChanged:{zoomed=$0},onTap:{showControls.toggle()},
            onPosition:{n in if data?.chapter.id==reader.chapter.id{scheduleProgress(page:n,count:images.count)}},
            ready:{loadedPages.insert($0)},limit:{if loadedPages.isEmpty{downloadLimited=true}},
            end:{endVisible=$0;checkEnd()},footer:AnyView(chapterEnd(reader).environmentObject(api)))
            .id(api.storageKey("position-"+reader.chapter.id)))
    }

    private func streamLocation(_ page:Int)->(ReaderPayload,Int)? {
        var remaining=page
        for part in stream {
            if remaining<=part.images.count {return (part,max(1,remaining))}
            remaining-=part.images.count
        }
        return nil
    }
    private func continuousReader(_ reader:ReaderPayload)->some View {
        let parts=stream.isEmpty ? [reader] : stream
        var markers:[Int:AnyView]=[:]
        var offset=0
        for part in parts {
            offset+=part.images.count
            markers[offset]=AnyView(streamEnd(part).environmentObject(api))
        }
        let preceding=parts.prefix(while:{$0.chapter.id != reader.chapter.id}).reduce(0){$0+$1.images.count}
        let savedAnchor=UserDefaults.standard.array(forKey:api.storageKey("position-"+parts[0].chapter.id)) as? [Double]
        let restoredRatio=savedAnchor?.first == Double(currentPage) && preceding==0 ? savedAnchor?.last ?? 0 : 0
        return ChapterCanvas(urls:parts.flatMap{$0.images.map{api.url($0.url)}},page:preceding+currentPage,jump:jumpID,
            key:api.storageKey("stream-"+parts[0].chapter.id),vertical:true,gap:CGFloat(pageGap),
            speed:autoScroll && phase == .active && !showSettings && !showComments && !showChapters ? autoScrollSpeed:0,
            doubleTap:doubleTap,magnification:magnification,zoomChanged:{zoomed=$0},onTap:{showControls.toggle()},
            onPosition:{ index in
                guard let (part,page)=streamLocation(index) else{return}
                if data?.chapter.id != part.chapter.id {
                    data=part;api.recordReading(part.series,chapter:part.chapter)
                    bookmark=UserDefaults.standard.integer(forKey:api.storageKey("bookmark-"+part.chapter.id))
                }
                scheduleProgress(page:page,count:part.images.count)
            },ready:{readyStreamPages.insert($0)},limit:{},end:{visible in endVisible=visible;if visible {autoScroll=false}},footer:nil,
            breaks:markers,initialRatio:CGFloat(max(0,min(1,restoredRatio))),onBreak:{ index in
                guard let (part,_)=streamLocation(index) else{return}
                revealedChapterEnds.insert(part.chapter.id)
                if stream.last?.chapter.id==part.chapter.id {Task{await appendNext(part)}}
                if readyStreamPages.contains(index),autoNext,!api.isCompleted(part.chapter.id) {Task{try? await api.markCompleted(part.chapter.id)}}
            },onAnchor:{index,fraction in
                if let (part,page)=streamLocation(index) {
                    UserDefaults.standard.set([Double(page),Double(fraction)],forKey:api.storageKey("position-"+part.chapter.id))
                }
            }).id(streamIdentity)
    }
    private func appendNext(_ part:ReaderPayload) async {
        guard !fetchingNext,let next=part.nextChapter,stream.last?.chapter.id==part.chapter.id else{return}
        fetchingNext=true;streamError=nil
        let identity=streamIdentity
        defer{if identity==streamIdentity{fetchingNext=false}}
        do {
            let response=try await api.reader(seriesSlug:series.slug,chapterSlug:next.slug,recordHistory:false)
            guard identity==streamIdentity,response.series.id==part.series.id,!stream.contains(where:{$0.chapter.id==response.chapter.id}) else{return}
            stream.append(response)
        } catch {if identity==streamIdentity{streamError=error.localizedDescription}}
    }
    private func streamEnd(_ part:ReaderPayload)->some View {
        VStack(alignment:.leading,spacing:14) {
            Label("Bölüm "+part.chapter.chapterNumber.formatted()+" sonu",systemImage:"book.closed").font(MWType.section)
            if inlineComments && revealedChapterEnds.contains(part.chapter.id) {CommentsView(targetType:"chapter",targetId:part.chapter.id,inline:true).id(part.chapter.id)}
            Divider()
            if let next=part.nextChapter {
                Text("Sonraki bölüm · "+next.chapterNumber.formatted()).font(MWType.section)
                if stream.last?.chapter.id==part.chapter.id {
                    if let streamError {Text(streamError).font(MWType.secondary);Button("Tekrar dene"){Task{await appendNext(part)}}}
                    else {ProgressView().tint(MWTheme.purple);Text("Sonraki bölüm hazırlanıyor").font(MWType.chapter)}
                } else {Label("Aşağı kaydırarak okumaya devam et",systemImage:"arrow.down").font(MWType.secondary)}
            } else {Text("Güncel bölüme ulaştın.").font(MWType.card);Text("Yeni bölümler yayınlandığında okumaya devam edebilirsin.").font(MWType.secondary)}
        }.padding(18).frame(maxWidth:.infinity,alignment:.leading).background(MWTheme.background).accessibilityIdentifier("chapter-end-"+part.chapter.id)
    }

    private func single(_ page:ChapterImage)->some View{
        ChapterCanvas(urls:[api.url(page.url)],page:page.pageOrder,jump:jumpID,key:"",vertical:false,gap:0,
                      speed:0,doubleTap:doubleTap,magnification:magnification,zoomChanged:{zoomed=$0},
                      onTap:{showControls.toggle()},onPosition:{_ in},ready:{loadedPages.insert($0)},
                      limit:{if loadedPages.isEmpty{downloadLimited=true}},end:{_ in},footer:nil)
            .id((data?.chapter.id ?? chapter.id)+"-"+page.id+layout+direction)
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
                        single(page)
                            .frame(width: geo.size.width / CGFloat(max(1, visible.count)), height: geo.size.height)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .onAppear { scheduleProgress(page: currentPage, count: images.count) }
            }
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance: 32).onEnded { gesture in
                let delta = gesture.translation
                guard !zoomed, abs(delta.width) > abs(delta.height) * 1.5 else { return }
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
        zoomed=false;currentPage = 1;loadedPages=[];complete=false;completionMessage=nil;endVisible=false
        streamIdentity=UUID();stream=[];fetchingNext=false;streamError=nil;revealedChapterEnds=[]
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
            readyStreamPages=[];revealedChapterEnds=[]
            stream=[response]
            data = response
            zoomed=false
            scheduleProgress(page: min(images.count,max(1,response.savedProgress?.lastPage ?? 1)),count: images.count)
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        guard !Task.isCancelled else{return}
        loading = false
    }

    private func chapterEnd(_ reader:ReaderPayload)->some View{
        VStack(spacing:12){
            Image(systemName: complete ? "checkmark.seal.fill" : "book.closed.fill").font(MWType.screen).foregroundStyle(MWTheme.mint)
            Text(reader.series.title).font(MWTheme.caption).foregroundStyle(MWTheme.muted).lineLimit(2)
            Text(complete ? "Bölüm tamamlandı":"Bölüm sonu").font(MWType.card)
            if let completionMessage{Text(completionMessage).font(MWType.chapter).foregroundStyle(.orange)}
            if !complete{Button(completing ? "Kaydediliyor…":"Okumayı tamamla"){Task{await finish(reader,advance:false)}}.buttonStyle(.borderedProminent).disabled(completing || !loadedPages.contains(images.count))}
            if inlineComments { CommentsView(targetType:"chapter",targetId:reader.chapter.id,inline:true).environmentObject(api) }
            HStack{Button("Önceki bölüm"){openChapter(reader.prevChapter)}.disabled(reader.prevChapter==nil);Spacer();SaveButton(item:series);Spacer();Button("Sonraki bölüm"){openChapter(reader.nextChapter)}.disabled(reader.nextChapter==nil)}.font(MWType.button)
            if reader.nextChapter==nil{Text("Yayımlanmış başka bölüm yok.").font(MWType.chapter).foregroundStyle(MWTheme.muted)}
            Button("Seriye dön"){dismiss()}.font(MWType.chapter)
        }.padding(20).frame(maxWidth:.infinity).background(MWTheme.background)
    }
    private func finish(_ reader:ReaderPayload,advance:Bool) async{
        guard data?.chapter.id==reader.chapter.id,!completing,!complete,loadedPages.contains(images.count) else{return}
        completing=true;defer{completing=false}
        do{try await api.markCompleted(reader.chapter.id);guard data?.chapter.id==reader.chapter.id else{return};complete=true;completionMessage=nil;if advance,let next=reader.nextChapter{openChapter(next)}}catch{completionMessage=error.localizedDescription}
    }

    private func scheduleProgress(page: Int, count: Int) {
        guard let id = data?.chapter.id else { return }
        if page != currentPage && layout != "vertical" {zoomed=false}
        currentPage = page
        api.saveProgress(seriesId:series.id,chapterId:id,page:page,pageCount:count)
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
    @AppStorage("mw-reader-auto-complete") private var autoNext=false
    @AppStorage("mw-inline-comments") private var inlineComments=true
    @AppStorage("mw-reader-auto-next") private var continuous=true
    @AppStorage("mw-double-zoom") private var magnification=2.5
    @AppStorage("mw-double-tap") private var doubleTap=true

    @AppStorage("mw-comment-sort") private var commentSort="newest"
    @AppStorage("mw-comment-preview-count") private var previewCount=5
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                settingsGroup("Okuma biçimi",icon:"rectangle.split.2x1") {
                Picker("Okuma biçimi", selection: $layout) {
                    Text("Dikey kaydırma").tag("vertical")
                    Text("Tek sayfa").tag("single")
                    Text("Çift sayfa").tag("double")
                }
                if layout != "vertical" { Picker("Sayfa yönü", selection: $direction) { Text("Sağdan sola").tag("rtl"); Text("Soldan sağa").tag("ltr") } }
                }
                settingsGroup("Hareket",icon:"arrow.up.and.down") {
                if layout == "vertical" {
                    Toggle("Otomatik kaydırma", isOn: $autoScroll)
                    if autoScroll { VStack(alignment: .leading) { Text("Hız \(Int(speed))"); Slider(value: $speed, in: 1...7, step: 1) } }
                    VStack(alignment: .leading) { Text("Sayfa aralığı \(Int(gap))"); Slider(value: $gap, in: 0...20, step: 2) }
                }
                Toggle("Kesintisiz bölüm okuma",isOn:$continuous)
                Text("Yorumlardan sonra aşağı kaydırarak sonraki bölüme geç.").font(MWType.chapter).foregroundStyle(MWTheme.muted)
                Toggle("Bölümü otomatik tamamla",isOn:$autoNext)

                }
                settingsGroup("Görünüm",icon:"sun.max") {
                Toggle("Tam ekranda aç",isOn:$immersive)
                VStack(alignment: .leading) {
                    Label("Karartma %\(Int(dim * 100))", systemImage: "moon.stars")
                    Slider(value: $dim, in: 0...0.65, step: 0.05).tint(MWTheme.purple)
                }
                Toggle("Ekranı açık tut",isOn:$keepAwake)
                Toggle("Çift dokunarak yakınlaştır",isOn:$doubleTap)
                if doubleTap {Slider(value:$magnification,in:1.5...4,step:0.25){ Text("Yakınlaştırma") } minimumValueLabel:{Text("1,5×")} maximumValueLabel:{Text(magnification.formatted(.number.locale(Locale(identifier:"tr_TR")))+"×")} }
                Picker("Arka plan", selection: $background) { Text("Gece").tag("dark"); Text("Siyah").tag("black"); Text("Kâğıt").tag("paper") }
                }
                settingsGroup("Yorumlar",icon:"text.bubble") {
                    Toggle("Bölüm sonunda yorumları göster",isOn:$inlineComments)
                    Picker("Sıralama",selection:$commentSort){Text("En yeni").tag("newest");Text("En beğenilen").tag("top");Text("En eski").tag("oldest")}
                    Picker("Yorum sayısı",selection:$previewCount){Text("3").tag(3);Text("5").tag(5)}
                }
                }.padding(16)
            }
            .tint(MWTheme.purple).background(MWTheme.background)
            .font(MWType.body).textCase(nil).navigationTitle("Okuyucu ayarları").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Bitti") { dismiss() }.tint(MWTheme.purple) } }
        }.preferredColorScheme(.dark).presentationDragIndicator(.visible)
    }
    private func settingsGroup<Content:View>(_ title:String,icon:String,@ViewBuilder content:()->Content)->some View {
        VStack(alignment:.leading,spacing:12){
            Label(title,systemImage:icon).font(MWType.section).foregroundStyle(MWTheme.lavender)
            VStack(alignment:.leading,spacing:14){content()}.padding(16).background(MWTheme.surface,in:RoundedRectangle(cornerRadius:14))
        }
    }
}
