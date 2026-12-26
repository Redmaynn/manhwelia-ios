import SwiftUI

struct CatalogView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var query = ""
    @State private var items: [SeriesCard] = []
    @State private var page = 1
    @State private var totalPages = 1
    @State private var loading = false
    @State private var error: String?
    @State private var searchTask: Task<Void, Never>?
    @State private var sort = "updated"
    @State private var requestID = UUID()
    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 13)]
    private let sorts = [("updated", "Güncel"), ("popular", "Popüler"), ("newest", "Yeni"), ("alpha", "A–Z")]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                searchBox
                if loading && items.isEmpty {
                    HStack(spacing: 14) { ArtworkSkeleton().frame(height: 210); ArtworkSkeleton().frame(height: 210) }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(sorts, id: \.0) { option in
                            Button {
                                sort = option.0
                                searchTask?.cancel()
                                searchTask = Task { await load(page: 1, append: false) }
                            } label: {
                                Text(option.1).font(.caption.bold()).padding(.horizontal, 15).padding(.vertical, 11)
                                    .background(sort == option.0 ? MWTheme.purple : MWTheme.surface, in: Capsule())
                                    .foregroundStyle(sort == option.0 ? Color.black : Color.white)
                            }.buttonStyle(.plain)
                        }
                    }
                }
                if !loading && error == nil && items.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").font(.largeTitle).foregroundStyle(MWTheme.purple)
                        Text("Seri bulunamadı").font(.headline)
                        Text("Başka bir arama deneyebilirsin.").font(.caption).foregroundStyle(MWTheme.muted)
                    }.frame(maxWidth: .infinity).padding(30)
                }
                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(items.indices, id: \.self) { index in
                        let item = items[index]
                        NavigationLink(value: item) { SeriesTile(item: item) }
                            .buttonStyle(.plain)
                            .task { if index >= items.count - 4 { await load(page: page + 1, append: true) } }
                    }
                }
                if loading { ProgressView().frame(maxWidth: .infinity).tint(MWTheme.purple).padding() }
                if let error {
                    VStack(spacing: 10) {
                        Image(systemName: "wifi.exclamationmark").font(.largeTitle).foregroundStyle(MWTheme.purple)
                        Text(error).multilineTextAlignment(.center).foregroundStyle(MWTheme.muted)
                        Button("Yeniden dene") { Task { await load(page: 1, append: false) } }.buttonStyle(.borderedProminent)
                    }.frame(maxWidth: .infinity).padding(25)
                }
            }.padding(.horizontal, 18).padding(.top, 10)
        }
        .background(MWTheme.backdrop.ignoresSafeArea())
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .toolbar(.hidden, for: .navigationBar)
        .refreshable { await load(page: 1, append: false) }
        .task { if items.isEmpty { await load(page: 1, append: false) } }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("MANHWELIA").font(.system(size: 12, weight: .black, design: .rounded)).tracking(3).foregroundStyle(MWTheme.purple)
                Text("Hikâyeni keşfet").font(.system(size: 27, weight: .bold, design: .rounded))
            }
            Spacer()
            Image(systemName: "book.pages.fill").font(.system(size: 22, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 48, height: 48).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 15))
        }
    }

    private var searchBox: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(MWTheme.muted)
            TextField("Seri ara", text: $query).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.search)
                .onChange(of: query) { _ in
                    searchTask?.cancel()
                    searchTask = Task { try? await Task.sleep(nanoseconds: 350_000_000); if !Task.isCancelled { await load(page: 1, append: false) } }
                }
            if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(MWTheme.muted) } }
        }.padding(14).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 15))
    }

    private func load(page requested: Int, append: Bool) async {
        guard !append || (!loading && requested <= totalPages) else { return }
        let current = UUID()
        requestID = current
        loading = true; error = nil
        do {
            let result = try await api.series(page: requested, query: query, sort: sort)
            guard requestID == current else { return }
            if append {
                let existing = Set(items.map(\.id))
                items += result.items.filter { !existing.contains($0.id) }
            } else { items = result.items }
            page = result.page; totalPages = result.totalPages
        } catch { if requestID == current && !Task.isCancelled { self.error = error.localizedDescription } }
        if requestID == current { loading = false }
    }
}

private struct SeriesTile: View {
    let item: SeriesCard
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ZStack(alignment: .bottomLeading) {
                CoverView(path: item.coverUrl).frame(maxWidth: .infinity).frame(height: 206).clipped()
                LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .center, endPoint: .bottom)
                    .frame(height: 90).clipShape(RoundedRectangle(cornerRadius: 16))
                if let status = item.status { Text(status).font(.caption2.bold()).foregroundStyle(.white).padding(9) }
            }
            Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(2).foregroundStyle(.white)
            if let genre = item.genres?.first?.nameTr { Text(genre).font(.caption).foregroundStyle(MWTheme.muted) }
        }.padding(9).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
