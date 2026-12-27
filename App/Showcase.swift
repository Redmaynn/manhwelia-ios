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
            Text("Manhwelia").font(.system(size: 21, weight: .bold)).tracking(-0.9)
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
                .frame(width: 44,height: 44).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 12))
        }.buttonStyle(.plain).accessibilityLabel(saved ? "Kütüphaneden çıkar" : "Kütüphaneye ekle")
    }
}

struct PosterTile: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let item: SeriesCard
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            CoverView(path: item.coverUrl)
                .overlay(alignment: .bottomLeading) {
                    if let rating = item.ratingAvg {
                        Label(rating.formatted(.number.precision(.fractionLength(1))), systemImage: "star.fill")
                            .font(.caption2.bold()).foregroundStyle(.white)
                            .padding(6).background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 6)).padding(6)
                    }
                }
            Text(item.title).font(.subheadline.bold()).lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.leading)
            HStack(spacing: 4) {
                if let number = api.latestNumber(item.id) {
                    Text("Bölüm \(number.formatted())").font(.caption2.bold()).lineLimit(1)
                }
                Spacer(minLength: 2)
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
    @State private var visible = false
    let items: [SeriesCard]
    let editor: Bool
    @Binding var tint: Color

    var body: some View {
        TabView(selection: $index) {
            ForEach(items.indices, id: \.self) { i in
                slide(items[i]).tag(i)
            }
        }.tabViewStyle(.page(indexDisplayMode: .never))
        .frame(height: vertical == .compact ? 190 : 246)
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 4) {
                ForEach(items.indices, id: \.self) { i in
                    Capsule().fill(.white.opacity(index == i ? 1 : 0.46)).frame(width: index == i ? 20 : 5,height: 5)
                }
            }.padding(6).background(MWTheme.background.opacity(0.75), in: Capsule()).padding(8)
        }
        .clipShape(RoundedRectangle(cornerRadius: 15,style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 15,style: .continuous).stroke(.white.opacity(0.14)))
        .padding(.horizontal, 16)
        .onChange(of: index) { i in
            if items.indices.contains(i) { withAnimation(reduced ? nil : .easeInOut(duration: 0.2)) { tint = colors[items[i].id] ?? MWTheme.purple } }
        }
        .onAppear { visible = true }
        .onDisappear { visible = false }
        .task(id: "\(index)-\(phase)-\(reduced)-\(visible)") {
            guard visible, phase == .active, !reduced, items.count > 1, !UIAccessibility.isVoiceOverRunning else { return }
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.22)) { index = (index + 1) % items.count }
        }
    }

    private func slide(_ item: SeriesCard) -> some View {
        GeometryReader { geo in
            let compact = geo.size.height < 210
            let coverWidth = min(geo.size.width * 0.38, (geo.size.height - 38) / 1.5)
            ZStack {
                if let banner = item.bannerUrl, banner != item.coverUrl {
                    RemoteArtwork(url: api.url(banner), fallback: api.url(item.coverUrl))
                } else {
                    (colors[item.id] ?? MWTheme.surface).opacity(0.42)
                }

                LinearGradient(colors: [MWTheme.background.opacity(0.98), MWTheme.background.opacity(0.85), (colors[item.id] ?? .indigo).opacity(0.48)], startPoint: .leading, endPoint: .trailing)
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: compact ? 5 : 9) {
                        Text(editor ? "EDİTÖRÜN SEÇİMİ" : "ÖNE ÇIKANLAR")
                            .font(.caption2.bold()).tracking(1).foregroundStyle(MWTheme.mint)
                        NavigationLink(value: item) {
                            Text(item.title).font(.system(size: compact ? 19 : 23, weight: .bold))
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
                        RemoteArtwork(url: api.url(item.coverUrl), trimCoverBars: true) { color in
                            colors[item.id] = color
                            if items.indices.contains(index), items[index].id == item.id { tint = color }
                        }
                        .frame(width: coverWidth, height: coverWidth * 1.5)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.22)))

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
