import SwiftUI
import UIKit

extension SeriesCard {
    var topics: [String] {
        (genres ?? []).compactMap(\.nameTr).filter { !["Manhwa","Manga","Manhua"].contains($0) }
    }
}

struct Brand: View {
    var body: some View {
        HStack(spacing: 8) {
            Path { p in
                p.move(to: CGPoint(x: 0, y: 5))
                for point in [(16,18),(32,5),(32,29),(24,22),(24,18),(16,25),(8,18),(8,22),(0,29)] {
                    p.addLine(to: CGPoint(x: CGFloat(point.0), y: CGFloat(point.1)))
                }
                p.closeSubpath()
                p.move(to: CGPoint(x: 16,y: 0))
                p.addLine(to: CGPoint(x: 20,y: 7))
                p.addLine(to: CGPoint(x: 16,y: 14))
                p.addLine(to: CGPoint(x: 12,y: 7))
                p.closeSubpath()
            }.fill(LinearGradient(colors: [.white, MWTheme.purple, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 32,height: 30)
            Text("Manhwelia").font(.system(size: 24, weight: .black, design: .rounded)).tracking(-0.9)
        }
    }
}

struct SaveButton: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let item: SeriesCard
    var body: some View {
        let saved = api.favoriteIDs.contains(item.id)
        Button {
            api.toggleLocalFavorite(item.id)
        } label: {
            Image(systemName: saved ? "bookmark.fill" : "bookmark")
                .font(.body.bold()).foregroundStyle(saved ? MWTheme.mint : Color.white)
                .frame(width: 46,height: 46).background(.ultraThinMaterial, in: Circle())
        }.buttonStyle(.plain).accessibilityLabel(saved ? "Kütüphaneden çıkar" : "Kütüphaneye ekle")
    }
}

struct PosterTile: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let item: SeriesCard
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            MWTheme.surface.aspectRatio(2.0 / 3.0, contentMode: .fit)
                .overlay { RemoteArtwork(url: api.url(item.coverUrl), fit: true) }
                .clipShape(RoundedRectangle(cornerRadius: 13,style: .continuous))
            Text(item.title).font(.subheadline.bold()).lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.leading)
            HStack(spacing: 4) {
                if let number = api.latestNumber(item.id) {
                    Text("Bölüm \(number.formatted())").font(.caption2.bold()).lineLimit(1)
                }
                Spacer(minLength: 2)
                if let rating = item.ratingAvg {
                    Label(rating.formatted(.number.precision(.fractionLength(1))), systemImage: "star.fill")
                        .font(.caption2.bold()).foregroundStyle(.yellow)
                }
                if api.favoriteIDs.contains(item.id) {
                    Image(systemName: "bookmark.fill").font(.caption2).foregroundStyle(MWTheme.mint)
                }
            }.foregroundStyle(MWTheme.muted)
        }.foregroundStyle(.white)
        .contextMenu {
            let saved = api.favoriteIDs.contains(item.id)
            Button(saved ? "Kütüphaneden çıkar" : "Kütüphaneye ekle") { api.toggleLocalFavorite(item.id) }
        }
    }
}

struct Showcase: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @Environment(\.verticalSizeClass) private var vertical
    @State private var index = 0
    @State private var colors: [String: Color] = [:]
    let items: [SeriesCard]
    let editor: Bool
    @Binding var tint: Color

    var body: some View {
        TabView(selection: $index) {
            ForEach(items.indices, id: \.self) { i in
                slide(items[i]).tag(i)
            }
        }.tabViewStyle(.page(indexDisplayMode: .never))
        .frame(height: vertical == .compact ? 210 : min(356, max(270, UIScreen.main.bounds.height * 0.35)))
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 4) {
                ForEach(items.indices, id: \.self) { i in
                    Capsule().fill(.white.opacity(index == i ? 1 : 0.46)).frame(width: index == i ? 20 : 5,height: 5)
                }
            }.padding(9).background(.black.opacity(0.45), in: Capsule()).padding(15)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22,style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22,style: .continuous).stroke(.white.opacity(0.14)))
        .padding(.horizontal, 16)
        .onChange(of: index) { i in
            if items.indices.contains(i) { withAnimation(.easeInOut(duration: 0.5)) { tint = colors[items[i].id] ?? MWTheme.purple } }
        }
        .task(id: "\(index)-\(phase)-\(reduced)") {
            guard phase == .active, !reduced, items.count > 1, !UIAccessibility.isVoiceOverRunning else { return }
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.48)) { index = (index + 1) % items.count }
        }
    }

    private func slide(_ item: SeriesCard) -> some View {
        GeometryReader { geo in
            let compact = geo.size.height < 245
            let coverWidth = min(geo.size.width * 0.35, geo.size.height * 0.50)
            ZStack {
                RemoteArtwork(url: api.url(item.bannerUrl ?? item.coverUrl), fallback: api.url(item.coverUrl))
                    .blur(radius: item.bannerUrl == nil ? 18 : 6)
                    .scaleEffect(1.15)
                LinearGradient(colors: [MWTheme.background.opacity(0.98), MWTheme.background.opacity(0.85), (colors[item.id] ?? .indigo).opacity(0.48)], startPoint: .leading, endPoint: .trailing)
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: compact ? 5 : 9) {
                        Text(editor ? "EDİTÖRÜN SEÇİMİ" : "ÖNE ÇIKANLAR")
                            .font(.caption2.bold()).tracking(1).foregroundStyle(MWTheme.mint)
                        NavigationLink(value: item) {
                            Text(item.title).font(.system(size: compact ? 19 : 23, weight: .heavy, design: .rounded))
                                .lineLimit(2).minimumScaleFactor(0.72).multilineTextAlignment(.leading)
                        }.buttonStyle(.plain)
                        HStack(spacing: 6) {
                            if let score = item.ratingAvg {
                                Label(score.formatted(.number.precision(.fractionLength(1))), systemImage: "star.fill").foregroundStyle(.yellow)
                            }
                            Text(item.topics.prefix(2).joined(separator: " • ")).lineLimit(1)
                        }.font(.caption2.bold())
                        if !compact, let summary = item.description, !summary.isEmpty {
                            Text(summary).font(.footnote).lineLimit(2).foregroundStyle(.white.opacity(0.82))
                        }
                        HStack(spacing: 5) {
                            NavigationLink { ShowcaseReader(item: item) } label: {
                                Label("Hemen Oku", systemImage: "play.fill")
                                    .font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.75)
                                    .frame(maxWidth: 135, minHeight: 42)
                                    .background(MWTheme.accent, in: Capsule())
                            }.buttonStyle(.plain)
                            SaveButton(item: item)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    NavigationLink(value: item) {
                        RemoteArtwork(url: api.url(item.coverUrl), fit: true) { color in
                            colors[item.id] = color
                            if items.indices.contains(index), items[index].id == item.id { tint = color }
                        }
                        .frame(width: coverWidth, height: coverWidth * 1.5)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.22)))
                        .shadow(color: .black.opacity(0.5), radius: 12, y: 6)
                    }.buttonStyle(.plain).accessibilityLabel(item.title)
                }.foregroundStyle(.white).padding(.horizontal, 14)
            }.frame(width: geo.size.width, height: geo.size.height).clipped()
        }
    }
}

private struct ShowcaseReader: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let item: SeriesCard
    @State private var target: Chapter?
    @State private var message: String?
    @State private var retry = 0

    var body: some View {
        Group {
            if let target {
                ReaderView(series: item, chapter: target)
            } else if let message {
                VStack {
                    Text(message)
                    Button("Yeniden dene") { retry += 1 }
                }
            } else {
                ProgressView("Bölüm açılıyor…")
            }
        }.task(id: retry) {
            guard target == nil else { return }
            message = nil
            do {
                let chapters = try await api.detail(slug: item.slug).chapters
                let recent = api.localHistory().first { $0.seriesId == item.id }
                target = chapters.first { $0.id == recent?.chapterId } ?? chapters.last
                if target == nil { message = "Henüz yayımlanmış bölüm yok." }
            } catch { if !Task.isCancelled { message = error.localizedDescription } }
        }
    }
}
