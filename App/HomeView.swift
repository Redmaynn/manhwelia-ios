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
                        Text("MANHWELIA").font(.system(size: 11, weight: .black, design: .rounded)).tracking(3.2).foregroundStyle(MWTheme.purple)
                        Text("Hikâyene devam et").font(.system(size: 27, weight: .bold, design: .rounded))
                    }; Spacer(); Image(systemName: "sparkles").font(.title2).foregroundStyle(MWTheme.purple)
                        .frame(width: 46, height: 46).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 15))
                }.padding(.horizontal, 18).padding(.top, 10)
                if loading { ProgressView().tint(MWTheme.purple).frame(maxWidth: .infinity).padding(40) }
                if let error, data == nil { errorCard(error) }
                if let data {
                    if let announcement = data.announcements?.first { announcementBanner(announcement) }
                    if let featured = data.featured?.first ?? data.trending?.first ?? data.latest?.first { featuredBanner(featured) }
                    shelf("Şimdi yükselişte", subtitle: "Okurların konuştuğu seriler", items: data.trending ?? [])
                    shelf("Yeni bölümler", subtitle: "Kaldığın yerden devam et", items: data.latest ?? [])
                    shelf("Editörün seçtikleri", subtitle: "Manhwelia ekibinden öneriler", items: data.editorsPicks ?? [])
                    shelf("En çok okunanlar", subtitle: "Topluluğun favorileri", items: data.popular ?? [])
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
        }.frame(maxWidth: .infinity, alignment: .leading).padding(15)
            .background(LinearGradient(colors: [MWTheme.surface, MWTheme.surface.opacity(0.72)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 17).stroke(MWTheme.purple.opacity(0.22), lineWidth: 1)).padding(.horizontal, 17)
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
            }.frame(height: 250).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24).stroke(.white.opacity(0.08), lineWidth: 1))
                .shadow(color: MWTheme.purple.opacity(0.16), radius: 20, y: 10)
        }.buttonStyle(.plain).padding(.horizontal, 17)
    }

    private func shelf(_ title: String, subtitle: String, items: [SeriesCard]) -> some View {
        guard !items.isEmpty else { return AnyView(EmptyView()) }
        return AnyView(
        VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 19, weight: .bold, design: .rounded))
                Text(subtitle).font(.caption).foregroundStyle(MWTheme.muted)
            }.padding(.horizontal, 18)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(items) { item in
                        NavigationLink(value: item) {
                            VStack(alignment: .leading, spacing: 7) {
                                CoverView(path: item.coverUrl, width: 116)
                                Text(item.title).font(.caption.bold()).lineLimit(2).foregroundStyle(.white).frame(width: 116, alignment: .leading)
                                Label(item.displayRating, systemImage: "star.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(.yellow)
                            }
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 17)
            }
        }
        )
    }

    private func errorCard(_ detail: String) -> some View {
        VStack(spacing: 13) {
            Image(systemName: "wifi.exclamationmark").font(.system(size: 29, weight: .medium)).foregroundStyle(MWTheme.purple)
            Text("Ana sayfa şu an yüklenemedi").font(.headline)
            Text(detail).font(.caption).foregroundStyle(MWTheme.muted).multilineTextAlignment(.center)
            Button { Task { await load() } } label: {
                Label("Yeniden dene", systemImage: "arrow.clockwise").font(.subheadline.bold()).padding(.horizontal, 16).padding(.vertical, 10)
            }.buttonStyle(.borderedProminent).tint(MWTheme.purple)
        }.frame(maxWidth: .infinity).padding(24)
            .background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(MWTheme.purple.opacity(0.2), lineWidth: 1))
            .padding(.horizontal, 18)
    }

    private func load() async {
        loading = data == nil; error = nil
        do { data = try await api.home() } catch { self.error = error.localizedDescription }
        loading = false
    }
}
