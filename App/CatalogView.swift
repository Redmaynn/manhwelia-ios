import SwiftUI

struct CatalogView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var items: [SeriesCard] = []
    @State private var genre = ""
    @State private var status = ""
    @State private var query = ""
    @State private var order = "Güncel"
    @State private var compact = false
    @State private var loading = true
    @State private var message: String?
    @State private var visibleCount = 24

    private var results: [SeriesCard] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var list = items.filter { item in
            (genre.isEmpty || item.topics.contains(genre)) &&
            (status.isEmpty || item.status == status) &&
            (term.isEmpty || item.title.range(of: term, options: [.caseInsensitive,.diacriticInsensitive], locale: Locale(identifier: "tr_TR")) != nil)
        }
        if order == "A–Z" { list.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending } }
        if order == "Yeni" { list.sort { (Int($0.id) ?? 0) > (Int($1.id) ?? 0) } }
        return list
    }

    var body: some View {
        let matches = results
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Keşfet").font(.system(size: 30,weight: .black,design: .rounded))
                    Spacer()
                    if let surprise = matches.randomElement() {
                        NavigationLink(value: surprise) {
                            Label("Şansımı dene", systemImage: "dice.fill").font(.caption.bold()).padding(11)
                                .background(MWTheme.accent,in: Capsule())
                        }.buttonStyle(.plain)
                    }
                }
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(MWTheme.muted)
                    TextField("Seri adı ara",text: $query).autocorrectionDisabled().submitLabel(.search)
                    if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }.accessibilityLabel("Aramayı temizle") }
                }.padding(14).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 14))
                ScrollView(.horizontal,showsIndicators: false) {
                    HStack {
                        ForEach([""] + Set(items.flatMap(\.topics)).sorted(),id: \.self) { topic in
                            Button { genre = topic } label: {
                                Text(topic.isEmpty ? "Tümü" : topic).font(.subheadline.bold())
                                    .padding(.horizontal,14).padding(.vertical,10)
                                    .foregroundStyle(genre == topic ? MWTheme.background : Color.white)
                                    .background(genre == topic ? MWTheme.mint : MWTheme.surface, in: Capsule())
                            }.buttonStyle(.plain)
                        }
                    }
                }
                HStack {
                    Text("\(matches.count) seri").font(.subheadline.bold()).foregroundStyle(MWTheme.muted)
                    Spacer()
                    Menu {
                        Picker("Sıralama",selection: $order) {
                            ForEach(["Güncel","Yeni","A–Z"],id: \.self) { Text($0) }
                        }
                        Picker("Yayın durumu",selection: $status) {
                            Text("Tüm durumlar").tag("")
                            ForEach(Set(items.compactMap(\.status)).sorted(),id: \.self) { Text($0) }
                        }
                    } label: {
                        Label(status.isEmpty ? order : status, systemImage: "slider.horizontal.3").font(.footnote.bold())
                    }
                    Button { compact.toggle() } label: {
                        Image(systemName: compact ? "square.grid.2x2" : "square.grid.3x3").frame(width: 40,height: 40)
                    }.accessibilityLabel("Kapak boyutunu değiştir")
                }
                if loading && items.isEmpty {
                    HStack { ArtworkSkeleton(); ArtworkSkeleton() }.frame(height: 218)
                } else if let message {
                    Text(message)
                    Button("Tekrar dene") { Task { await load() } }
                } else if matches.isEmpty {
                    Text("Bu seçime uygun seri bulunamadı.").foregroundStyle(MWTheme.muted)
                    Button("Filtreleri temizle") { genre = ""; status = ""; query = "" }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: compact ? 96 : 138),spacing: 12,alignment: .top)], spacing: 20) {
                    ForEach(matches.prefix(visibleCount)) { item in
                        NavigationLink(value: item) { PosterTile(item: item) }.buttonStyle(.plain)
                    }
                }
                if matches.count > visibleCount {
                    Button { visibleCount += 24 } label: {
                        Label("Daha fazla seri göster", systemImage: "chevron.down")
                            .font(.subheadline.bold()).frame(maxWidth: .infinity).padding(14)
                            .background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                    }.buttonStyle(.plain)
                }
            }.padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: query) { _ in visibleCount = 24 }
        .onChange(of: genre) { _ in visibleCount = 24 }
        .onChange(of: status) { _ in visibleCount = 24 }
        .onChange(of: order) { _ in visibleCount = 24 }
        .background(MWTheme.backdrop.ignoresSafeArea())
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { api.refreshCatalog(); await load() }
        .task { if items.isEmpty { await load() } }
    }

    private func load() async {
        loading = true
        message = nil
        defer { loading = false }
        do { items = try await api.discover() }
        catch { if !Task.isCancelled { message = error.localizedDescription } }
    }
}
