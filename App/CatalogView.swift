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
    private let columns = [GridItem(.flexible(), spacing: 13), GridItem(.flexible(), spacing: 13)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                searchBox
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
        .background(MWTheme.background.ignoresSafeArea())
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .toolbar(.hidden, for: .navigationBar)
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
        guard !loading, requested <= totalPages || requested == 1 else { return }
        loading = true; error = nil
        do {
            let result = try await api.series(page: requested, query: query)
            if append { items += result.items } else { items = result.items }
            page = result.page; totalPages = result.totalPages
        } catch { self.error = error.localizedDescription }
        loading = false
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
                Label(item.displayRating, systemImage: "star.fill").font(.caption.bold()).foregroundStyle(.white).padding(9)
            }
            Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(2).foregroundStyle(.white)
            Text("\(item.totalChapters ?? 0) bölüm").font(.caption).foregroundStyle(MWTheme.muted)
        }.padding(9).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
