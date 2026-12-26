import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var data: HomePayload?
    @State private var loading = true
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("MANHWELIA").font(.system(size: 12, weight: .black, design: .rounded)).tracking(3).foregroundStyle(MWTheme.purple)
                        Text("Yeni dünyalar seni bekliyor").font(.system(size: 25, weight: .bold, design: .rounded))
                    }; Spacer(); Image(systemName: "sparkles").font(.title2).foregroundStyle(MWTheme.purple)
                }
                if loading { ProgressView().tint(MWTheme.purple).frame(maxWidth: .infinity).padding(40) }
                if let error { Text(error).foregroundStyle(.orange) }
                if let data {
                    if let announcement = data.announcements?.first { announcementBanner(announcement) }
                    if let featured = data.featured?.first { featuredBanner(featured) }
                    shelf("Trend", items: data.trending ?? [])
                    shelf("Son güncellenenler", items: data.latest ?? [])
                    shelf("Editör seçimi", items: data.editorsPicks ?? [])
                    shelf("Popüler seriler", items: data.popular ?? [])
                }
            }.padding(.vertical, 12)
        }
        .background(MWTheme.background.ignoresSafeArea())
        .navigationDestination(for: SeriesCard.self) { SeriesDetailView(series: $0) }
        .toolbar(.hidden, for: .navigationBar)
        .refreshable { await load() }
        .task { if data == nil { await load() } }
    }

    private func announcementBanner(_ item: Announcement) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label("DUYURU", systemImage: "megaphone.fill").font(.system(size: 10, weight: .black)).tracking(1.5).foregroundStyle(MWTheme.purple)
            Text(item.title).font(.subheadline.bold())
            Text(item.content).font(.caption).foregroundStyle(MWTheme.muted).lineLimit(3)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(14)
            .background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 16)).padding(.horizontal, 17)
    }

    private func featuredBanner(_ item: SeriesCard) -> some View {
        NavigationLink(value: item) {
            ZStack(alignment: .bottomLeading) {
                if let url = api.url(item.bannerUrl ?? item.coverUrl) {
                    AsyncImage(url: url) { phase in if case .success(let image) = phase { image.resizable().scaledToFill() } else { MWTheme.surface } }
                        .frame(height: 235).clipped()
                } else { MWTheme.surface.frame(height: 235) }
                LinearGradient(colors: [.clear, .black.opacity(0.88)], startPoint: .center, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 7) {
                    Text("ÖNE ÇIKAN").font(.system(size: 10, weight: .black)).tracking(2).foregroundStyle(MWTheme.purple)
                    Text(item.title).font(.title2.bold()).lineLimit(2)
                    Label(item.displayRating, systemImage: "star.fill").font(.caption.bold()).foregroundStyle(.yellow)
                }.padding(17)
            }.frame(height: 235).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }.buttonStyle(.plain).padding(.horizontal, 17)
    }

    private func shelf(_ title: String, items: [SeriesCard]) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack { Text(title).font(.title3.bold()); Spacer(); Image(systemName: "arrow.right").foregroundStyle(MWTheme.purple) }.padding(.horizontal, 17)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(items) { item in
                        NavigationLink(value: item) {
                            VStack(alignment: .leading, spacing: 7) {
                                CoverView(path: item.coverUrl, width: 116)
                                Text(item.title).font(.caption.bold()).lineLimit(2).foregroundStyle(.white).frame(width: 116, alignment: .leading)
                            }
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 17)
            }
        }
    }

    private func load() async {
        loading = data == nil; error = nil
        do { data = try await api.home() } catch { self.error = error.localizedDescription }
        loading = false
    }
}
