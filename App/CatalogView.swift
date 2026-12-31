import SwiftUI

struct CatalogView: View {
    var pushed=false
    var initialGenre = ""
    @State private var filters = false
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var items: [SeriesCard] = []
    @State private var genre = ""
    @State private var status = ""
    @State private var query = ""
    @FocusState private var searchFocused: Bool
    @State private var searchTerm = ""
    @State private var type = ""
    @AppStorage("mw-recent-searches") private var searchHistoryData = ""
    @State private var order = "Güncel"
    @State private var compact = false
    @State private var loading = true
    @State private var message: String?
    @State private var visibleCount = 24
    @State private var surprise: SeriesCard?

    private var results: [SeriesCard] {
        let term = searchTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        var list = items.filter { item in
            (genre.isEmpty || item.topics.contains(genre)) &&
            (status.isEmpty || item.status == status) &&
            (type.isEmpty || item.type == type) &&
            (term.isEmpty || ([item.title] + item.topics).contains { $0.range(of: term, options: [.caseInsensitive,.diacriticInsensitive], locale: Locale(identifier: "tr_TR")) != nil })
        }
        if order == "A–Z" { list.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending } }
        if order == "Popüler" { let index=api.popularityIndex();list.sort{(index[$0.id] ?? 0) > (index[$1.id] ?? 0)} }
        if order == "Yeni" { list.sort { (Int($0.id) ?? 0) > (Int($1.id) ?? 0) } }
        if order == "Puan" { list.sort { ($0.ratingAvg ?? -1) > ($1.ratingAvg ?? -1) } }
        return list
    }

    private var searchHistory: [String] {
        (try? JSONDecoder().decode([String].self, from: Data(searchHistoryData.utf8))) ?? []
    }

    private func rememberSearch() {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        let recent = [term] + searchHistory.filter { $0.localizedCaseInsensitiveCompare(term) != .orderedSame }
        if let data = try? JSONEncoder().encode(Array(recent.prefix(8))), let value = String(data: data, encoding: .utf8) { searchHistoryData = value }
    }

    var body: some View {
        let matches = results
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Keşfet").font(MWType.large).tracking(-0.7)
                    Spacer()
                    if !matches.isEmpty {
                        Button { surprise = matches.randomElement() } label: {
                            Label("Şansımı dene", systemImage: "dice.fill").font(MWType.chapter).padding(11)
                                .foregroundStyle(MWTheme.lavender).background(MWTheme.raised,in: Capsule())
                        }.buttonStyle(.plain)
                    }
                }
                if api.offlineCatalog {
                    Label("Çevrimdışı · Son kaydedilen katalog", systemImage: "wifi.slash").font(MWType.chapter).foregroundStyle(MWTheme.muted)
                }
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(MWTheme.muted)
                    TextField("Seri veya tür ara",text: $query).autocorrectionDisabled().focused($searchFocused).submitLabel(.search).onSubmit {
                        rememberSearch()
                        searchFocused = false
                    }
                    if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }.accessibilityLabel("Aramayı temizle") }
                }.padding(.horizontal,14).frame(minHeight:48).background(MWTheme.soft,in:RoundedRectangle(cornerRadius:14)).overlay{RoundedRectangle(cornerRadius:14).stroke(searchFocused ? MWTheme.purple:MWTheme.border)}
                if query.isEmpty && !searchHistory.isEmpty {
                    HStack { Text("Son aramalar").font(MWType.chapter).foregroundStyle(MWTheme.muted); Spacer(); Button("Temizle") { searchHistoryData = "" }.font(MWType.chapter) }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(searchHistory, id: \.self) { term in
                                Button { query = term } label: { Label(term, systemImage: "clock").font(MWType.chapter).padding(8).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 8)) }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                ScrollView(.horizontal,showsIndicators: false) {
                    HStack {
                        ForEach([""] + Set(items.flatMap(\.topics)).sorted(),id: \.self) { topic in
                            Button { genre = genre == topic ? "" : topic } label: {
                                Text(topic.isEmpty ? "Tümü" : topic).font(MWType.button)
                                    .padding(.horizontal,12).padding(.vertical,8)
                                    .foregroundStyle(genre == topic ? MWTheme.ink : MWTheme.muted)
                                    .background(genre == topic ? MWTheme.deep : MWTheme.surface, in: Capsule())
                            }.buttonStyle(.plain)
                        }
                    }
                }
                HStack {
                    Text("\(matches.count) seri").font(MWType.button).foregroundStyle(MWTheme.muted)
                    Spacer()
                    Button { filters = true } label: {
                        let count = [genre,status,type].filter { !$0.isEmpty }.count
                        Label(count == 0 ? order : "Filtreler (\(count))",systemImage:"slider.horizontal.3")
                            .font(MWType.button).frame(minHeight:44)
                    }
                    Button { compact.toggle() } label: {
                        Image(systemName: compact ? "square.grid.2x2" : "square.grid.3x3").frame(width: 40,height: 40)
                    }.accessibilityLabel("Kapak boyutunu değiştir")
                }
                if !status.isEmpty || !type.isEmpty || !genre.isEmpty {
                    Button("Filtreleri temizle") { status="";type="";genre="" }.font(MWType.chapter)
                }
                if loading && items.isEmpty {
                    HStack { ArtworkSkeleton(); ArtworkSkeleton() }.frame(height: 218)
                } else if let message {
                    Text(message)
                    Button("Tekrar dene") { Task { await load() } }
                } else if matches.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").font(MWType.screen).foregroundStyle(MWTheme.purple)
                        Text("Sonuç bulunamadı").font(MWType.body).foregroundStyle(MWTheme.muted)
                    }.frame(maxWidth: .infinity).padding(.vertical, 24)
                    Button("Aramayı sıfırla") { genre = ""; status = ""; type = ""; query = "" }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: compact ? 88 : 132),spacing: 12,alignment: .top)], spacing: 20) {
                    ForEach(matches.prefix(visibleCount)) { item in
                        NavigationLink(value: item) { PosterTile(item: item) }.buttonStyle(.plain)
                            .accessibilityIdentifier("catalog-series-\(item.id)")
                            .simultaneousGesture(TapGesture().onEnded { rememberSearch() })
                    }
                }
                if matches.count > visibleCount {
                    Button { visibleCount += 24 } label: {
                        Label("Daha fazla seri göster", systemImage: "chevron.down")
                            .font(MWType.button).frame(maxWidth: .infinity).padding(14)
                            .background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                    }.buttonStyle(.plain)
                }
            }.padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $filters) {
            NavigationStack {
                Form {
                    Section("Gösterim") {
                        Picker("Sıralama",selection: $order) {
                            ForEach(["Güncel","Popüler","Yeni","A–Z","Puan"],id: \.self) { Text($0) }
                        }
                        Picker("Tür",selection:$genre){
                            Text("Tümü").tag("")
                            ForEach(Set(items.flatMap(\.topics)).sorted(),id:\.self){Text($0).tag($0)}
                        }
                        Picker("Yayın durumu",selection: $status) {
                            Text("Tüm durumlar").tag("")
                            ForEach(Set(items.compactMap(\.status)).sorted(),id: \.self) { Text($0) }
                        }
                        Picker("Seri tipi", selection: $type) {
                            Text("Tüm formatlar").tag("")
                            ForEach(Set(items.compactMap(\.type)).filter { !$0.isEmpty }.sorted(), id: \.self) { Text($0) }
                        }

                    }
                    Button("Tümünü sıfırla") { genre = ""; type = ""; status = ""; order = "Güncel" }
                }.scrollContentBackground(.hidden).background(MWTheme.background)
                .navigationTitle("Filtreler").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("\(matches.count) seri göster") { filters = false } }
            }.presentationDetents([.medium,.large]).presentationDragIndicator(.visible)
        }
        .task(id: query) {
            if !query.isEmpty { try? await Task.sleep(nanoseconds: 220_000_000) }
            guard !Task.isCancelled else { return }
            searchTerm = query; visibleCount = 24
        }
        .onChange(of: genre) { _ in visibleCount = 24 }
        .onChange(of: status) { _ in visibleCount = 24 }
        .onChange(of: order) { _ in visibleCount = 24 }
        .onChange(of: type) { _ in visibleCount = 24 }
        .background(MWTheme.backdrop.ignoresSafeArea())
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .navigationDestination(isPresented: Binding(get: { surprise != nil }, set: { if !$0 { surprise = nil } })) {
            if let surprise { SeriesDetailView(series: surprise) }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(pushed ? .visible : .hidden,for:.navigationBar)
        .toolbarBackground(MWTheme.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .refreshable { api.refreshCatalog(); await load() }
        .task { if !initialGenre.isEmpty { genre = initialGenre };  if items.isEmpty { await load() }  }
    }

    private func load() async {
        loading = true
        message = nil
        defer { loading = false }
        do { items = try await api.discover() }
        catch { if !Task.isCancelled { message = error.localizedDescription } }
    }
}
