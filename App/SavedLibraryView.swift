import SwiftUI

private struct ShelfEntry: Identifiable {
    let card: SeriesCard
    let recent: ReadingHistoryItem?
    let favorite: Bool
    let state: String
    let newer: Bool
    let fraction: Double
    var id: String { card.id }
}

struct SavedLibraryView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("mw-library-grid") private var grid = true
    @AppStorage("mw-library-columns") private var columns=2
    @State private var history: [ReadingHistoryItem] = []
    @State private var catalog: [SeriesCard] = []
    @State private var states: [String:String] = [:]
    @State private var selection = "Tümü"
    @State private var search = ""
    @State private var order = "Son okunan"
    @State private var onlyNew = false
    @State private var error: String?
    @State private var loading = true
    @State private var managing: ShelfEntry?
    private let categories = ["Tümü","Okuyorum","Favoriler","Daha Sonra","Tamamlananlar","Okuma Geçmişi"]
    private var timeline: Bool { selection == categories.last }

    private var entries: [ShelfEntry] {
        let recents = Dictionary(history.map { ($0.seriesId,$0) }, uniquingKeysWith: { a,_ in a })
        let cards = Dictionary(catalog.filter { recents[$0.id] != nil || api.favoriteIDs.contains($0.id) || states[$0.id] != nil }.map { ($0.id,$0) }, uniquingKeysWith: { a,_ in a })
        var seen=Set<String>()
        var ids = history.map(\.seriesId).filter{seen.insert($0).inserted}
        ids += cards.keys.filter { recents[$0] == nil }.sorted()
        return ids.compactMap { id in
            let recent = recents[id]
            guard let card = cards[id] ?? recent?.libraryCard else { return nil }
            let newer = recent.map { (api.latestNumber(id) ?? $0.chapterNumber) > $0.chapterNumber } ?? false
            let fraction = recent.map { api.progressFraction(for: $0.chapterId) } ?? 0
            return ShelfEntry(card: card, recent: recent, favorite: api.favoriteIDs.contains(id),
                              state: states[id] ?? (recent == nil ? "Daha Sonra" : "Okuyorum"),
                              newer: newer, fraction: fraction)
        }
    }

    private func matches(_ items: [ShelfEntry]) -> [ShelfEntry] {
        let result = items.filter { row in
            let included = timeline ? row.recent != nil : selection == "Tümü" || selection == row.state || (selection == "Favoriler" && row.favorite)
            return included && (!onlyNew || row.newer) && (search.isEmpty || row.card.title.localizedCaseInsensitiveContains(search))
        }
        if timeline { return result }
        switch order {
        case "A–Z": return result.sorted { $0.card.title.localizedStandardCompare($1.card.title) == .orderedAscending }
        case "Son eklenen": return result.sorted { api.savedAt($0.id) > api.savedAt($1.id) }
        default: return result
        }
    }

    var body: some View {
        let all = entries
        let rows = matches(all)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                header(all)
                if let notice = api.libraryNotice { Text(notice).font(MWType.chapter).foregroundStyle(.orange) }
                if let error { Button(error + " · Tekrar dene") { Task { await load() } }.font(MWType.secondary) }
                if selection == "Tümü", search.isEmpty, !onlyNew, all.count > 1,
                   let active = all.first(where: { $0.state == "Okuyorum" && $0.recent != nil && $0.fraction < 1 }) {
                    resume(active, featured: true)
                }
                controls
                if loading && rows.isEmpty { ArtworkSkeleton().frame(height: 156) }
                else if rows.isEmpty && error == nil { empty }
                else if timeline {
                    let grouped = Dictionary(grouping: rows, by: bucket)
                    ForEach(0..<5, id: \.self) { index in
                        if let items = grouped[index] {
                            Text(["Bugün","Dün","Bu hafta","Daha önce","Tarihsiz kayıtlar"][index]).font(MWType.card)
                            ForEach(items) { row in resume(row, featured: false) }
                        }
                    }
                } else if rows.count == 1, let single = rows.first {
                    if single.recent != nil {
                        VStack(alignment:.leading,spacing:8){resume(single, featured: true);HStack{if single.newer{Label("Yeni bölüm",systemImage:"sparkle").font(MWType.chapter).foregroundStyle(MWTheme.purple)};Spacer();Button{managing=single}label:{Label("Yönet",systemImage:"ellipsis.circle").font(MWType.chapter)}}.padding(.horizontal,8)}
                    } else { cell(single, list: true) }
                } else if grid {
                    LazyVGrid(columns: Array(repeating:GridItem(.flexible(), spacing:12, alignment:.top),count:typeSize.isAccessibilitySize ? 2: max(2,min(3,columns))), spacing:20) {
                        ForEach(rows) { row in cell(row, list: false) }
                    }
                } else {
                    ForEach(rows) { row in HStack { cell(row, list:true); if let h=row.recent { NavigationLink{ReaderView(series:row.card,chapter:h.libraryChapter)}label:{Image(systemName:"play.circle.fill").font(MWType.screen).frame(width:44,height:44)}.accessibilityLabel("Devam et") } }; Divider() }
                }
            }.padding(MWTheme.gutter)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(MWTheme.backdrop.ignoresSafeArea())
        .navigationTitle("Kütüphane").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement:.principal) { Text("Kütüphanem").font(MWType.section).frame(maxWidth:.infinity,alignment:.leading) } }
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .task(id: api.user?.id) { await load() }
        .onAppear { history = api.localHistory(); states = UserDefaults.standard.dictionary(forKey:api.storageKey("shelves")) as? [String:String] ?? [:] }
        .onChange(of: api.user?.id) { _ in history = api.localHistory(); managing = nil; search = ""; states = UserDefaults.standard.dictionary(forKey:api.storageKey("shelves")) as? [String:String] ?? [:] }
        .onChange(of: api.libraryRevision) { _ in history = api.localHistory() }
        .refreshable { api.refreshCatalog(); await api.syncLibrary(); await load() }
        .sheet(item: $managing) { row in
            VStack(alignment: .leading, spacing: 20) {
                Text(row.card.title).font(MWType.card).lineLimit(2)
                actions(row)
                Text("Okuma durumu bu cihazda saklanır.").font(MWType.chapter).foregroundStyle(MWTheme.muted)
            }.padding(24).presentationDetents([.medium,.large]).presentationDragIndicator(.visible)
        }
    }

    private func header(_ items:[ShelfEntry])->some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(items.count) seri   ·   \(api.favoriteIDs.count) favori   ·   \(items.filter{$0.newer}.count) güncelleme")
                .font(MWType.chapter).foregroundStyle(MWTheme.lavender)
            HStack {
                Image(systemName: "magnifyingglass")
                TextField("Kütüphanede ara", text: $search, prompt: Text("Kütüphanede ara").foregroundColor(MWTheme.muted))
                if !search.isEmpty { Button { search = "" } label: { Image(systemName: "xmark.circle.fill") }.accessibilityLabel("Temizle") }
            }.padding(.horizontal,14).frame(minHeight:46).background(MWTheme.soft, in: RoundedRectangle(cornerRadius: 13))
        }
    }

    private var controls: some View {
        VStack(spacing: 4) {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:typeSize.isAccessibilitySize ? 2:3),spacing:6) {
                    ForEach(categories,id: \.self) { name in
                        Button { withAnimation(reduced ? nil:MWTheme.motion){selection = name} } label: {
                            Text(name).font(MWType.chapter).foregroundStyle(name == selection ? .white : MWTheme.muted)
                                .frame(maxWidth:.infinity,minHeight:40).background(name==selection ? MWTheme.deep:MWTheme.surface,in:RoundedRectangle(cornerRadius:10))
                        }
                    }
            }
            HStack {
                if !timeline {
                    Menu {
                        Picker("Sırala", selection: $order) {
                            ForEach(["Son okunan","Son eklenen","A–Z"],id: \.self) { Text($0) }
                        }
                    } label: { Label(order, systemImage: "arrow.up.arrow.down") }
                }
                Spacer()
                Button { onlyNew.toggle() } label: {
                    Label("Yeni bölüm", systemImage: onlyNew ? "checkmark.circle.fill" : "circle")
                }.foregroundStyle(onlyNew ? MWTheme.purple : MWTheme.muted)
                if !timeline {
                    if grid { Menu { Button("2 sütun"){columns=2};Button("3 sütun"){columns=3} }label:{Image(systemName:"square.grid.3x3").frame(width:32,height:44)}.accessibilityLabel("Sütun sayısı") }
                    Button { withAnimation(reduced ? nil : MWTheme.motion) { grid.toggle() } } label: {
                        Image(systemName: grid ? "list.bullet" : "square.grid.2x2").frame(width: 44,height: 44)
                    }.accessibilityLabel(grid ? "Liste görünümü" : "Izgara görünümü")
                }
            }.font(MWType.chapter).frame(minHeight: 44)
        }
    }

    private func cell(_ row: ShelfEntry, list: Bool) -> some View {
        let layout = list ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
        return NavigationLink(value: row.card) {
            layout {
                CoverView(path: row.card.coverUrl, width: list ? 60 : nil)
                    .overlay(alignment: .topTrailing) {
                        if row.favorite { Image(systemName: "bookmark.fill").font(MWType.chapter).padding(6).background(.black.opacity(0.72), in: Circle()).padding(4) }
                    }
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.card.title).font(MWType.card).lineLimit(list ? 2 : 3,reservesSpace: !list)
                    if let h = row.recent {
                        Text("Bölüm \(h.chapterNumber.formatted()) · %\(Int(row.fraction*100))").font(MWType.chapter).foregroundStyle(MWTheme.muted)
                        ProgressView(value: row.fraction).tint(MWTheme.purple)
                    } else { Text(row.state).font(MWType.chapter).foregroundStyle(MWTheme.muted) }
                    if row.newer { Text("Yeni bölüm").font(MWType.chapter).foregroundStyle(MWTheme.purple) }
                }.frame(maxWidth: .infinity,alignment: .leading)
            }.multilineTextAlignment(.leading).contentShape(Rectangle())
        }.buttonStyle(.plain).contextMenu {
            Button("Kütüphaneyi düzenle") { managing = row }
            actions(row)
        }
    }

    @ViewBuilder private func actions(_ row: ShelfEntry) -> some View {
        ForEach(["Okuyorum","Daha Sonra","Tamamlananlar"],id: \.self) { status in
            Button {
                states[row.id] = status
                UserDefaults.standard.set(states,forKey: api.storageKey("shelves"))
                managing = nil
            } label: { Label(status, systemImage: row.state == status ? "checkmark.circle.fill" : "circle") }
        }
        if states[row.id] != nil {
            Button("Durumu sıfırla") {
                states.removeValue(forKey: row.id)
                UserDefaults.standard.set(states,forKey: api.storageKey("shelves"))
                managing = nil
            }
        }
        Button(row.favorite ? "Favorilerden çıkar" : "Favorilere ekle") { api.toggleLocalFavorite(row.id); managing = nil }
            .disabled(api.pendingFavoriteIDs.contains(row.id))
    }

    @ViewBuilder private func resume(_ row: ShelfEntry, featured: Bool) -> some View {
        if let h = row.recent {
            NavigationLink { ReaderView(series: row.card, chapter: h.libraryChapter) } label: {
                HStack(spacing: 12) {
                    CoverView(path: row.card.coverUrl, width: featured ? 92 : 52)
                    VStack(alignment: .leading, spacing: 8) {
                        if featured { Text("Devam et").font(MWType.chapter) .tracking(0.2).foregroundStyle(MWTheme.purple) }
                        Text(row.card.title).font(MWType.card).lineLimit(2)
                        Text("Bölüm \(h.chapterNumber.formatted()) · Sayfa \(max(1,api.progress(for:h.chapterId)))")
                            .font(MWType.chapter).foregroundStyle(MWTheme.muted)
                        HStack{ProgressView(value: row.fraction).tint(MWTheme.purple);Text("%"+String(Int((row.fraction*100).rounded()))).font(MWType.chapter)}
                        if featured,let latest=api.latestNumber(row.id){Text("Son bölüm "+latest.formatted()).font(MWType.chapter).foregroundStyle(MWTheme.muted)}
                    }
                    Spacer(minLength:0); Image(systemName: "play.circle.fill").font(MWType.screen).foregroundStyle(MWTheme.lavender)
                }.multilineTextAlignment(.leading).padding(featured ? 12 : 0)
                    .background(featured ? MWTheme.raised : Color.clear, in: RoundedRectangle(cornerRadius: 12))
            }.buttonStyle(.plain).contextMenu { actions(row) }
        }
    }

    private var empty: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle().fill(RadialGradient(colors:[MWTheme.primary.opacity(0.29),.clear],center:.center,startRadius:5,endRadius:90)).frame(width:180,height:180)
                HStack(alignment:.bottom,spacing:4){
                    ForEach(0..<4,id:\.self){i in
                        RoundedRectangle(cornerRadius:4).fill([MWTheme.primary,MWTheme.lavender,MWTheme.deep,MWTheme.purple][i])
                            .frame(width:17,height:CGFloat([62,80,66,74][i]))
                            .overlay{VStack{Capsule().frame(height:2);Spacer();Image(systemName:i==1 ? "moon.fill":"sparkle").font(MWType.chapter);Spacer();Capsule().frame(height:3)}.padding(.vertical,8).padding(.horizontal,3).foregroundStyle(MWTheme.soft)}
                            .rotationEffect(.degrees(i==3 ? 18:0),anchor:.bottom)
                    }
                }.padding(.horizontal,28).padding(.bottom,4).overlay(alignment:.bottom){Capsule().fill(MWTheme.lavender).frame(height:4)}
                Image(systemName:"sparkles").foregroundStyle(MWTheme.gold).offset(x:60,y:-48)
            }.frame(height:138).accessibilityHidden(true)
            Text(selection == "Tümü" && search.isEmpty && !onlyNew ? "Kütüphanen henüz boş" : "Sonuç bulunamadı").font(MWType.card)
            Text(selection == "Tümü" && search.isEmpty && !onlyNew ? "Sevdiğin serileri kaydet, kaldığın yerden devam et." : "Aramanı veya filtreleri değiştir.").font(MWType.body).foregroundStyle(MWTheme.muted)
            NavigationLink { CatalogView(pushed:true) } label: { Label("Serileri keşfet", systemImage: "safari").padding(12).background(MWTheme.accent,in: RoundedRectangle(cornerRadius: 8)) }.buttonStyle(.plain)
        }.multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical,24)
    }

    private func bucket(_ row: ShelfEntry) -> Int {
        let seconds = UserDefaults.standard.double(forKey: api.storageKey("read-at-"+row.id))
        guard seconds > 0 else { return 4 }
        let date = Date(timeIntervalSince1970: seconds), calendar = Calendar.current
        if calendar.isDateInToday(date) { return 0 }
        if calendar.isDateInYesterday(date) { return 1 }
        return calendar.isDate(date,equalTo: Date(),toGranularity: .weekOfYear) ? 2 : 3
    }

    private func load() async {
        managing = nil
        history = api.localHistory()
        states = UserDefaults.standard.dictionary(forKey: api.storageKey("shelves")) as? [String:String] ?? [:]
        loading = true
        error = nil
        do { let items = try await api.discover(); if !Task.isCancelled { catalog = items } }
        catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        if !Task.isCancelled { loading = false }
    }
}

extension ReadingHistoryItem {
    var libraryCard: SeriesCard {
        SeriesCard(id: seriesId, slug: seriesSlug, title: seriesTitle, description: nil, type: nil, status: nil, coverUrl: coverUrl, bannerUrl: nil, ratingAvg: nil, ratingCount: nil, totalChapters: nil, genres: nil)
    }
    var libraryChapter: Chapter {
        Chapter(id: chapterId, seriesId: seriesId, chapterNumber: chapterNumber, title: chapterTitle, slug: chapterSlug, pageCount: 0, publishState: "published")
    }
}
