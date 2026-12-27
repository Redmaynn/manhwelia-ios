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
    @Binding var tint: Color

    var body: some View {
        TabView(selection: $index) {
            ForEach(items.indices, id: \.self) { i in
                slide(items[i]).tag(i)
            }
        }.tabViewStyle(.page(indexDisplayMode: .never))
        .frame(height: vertical == .compact ? 235 : 300)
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
            if items.indices.contains(i) { tint = colors[items[i].id] ?? MWTheme.purple }
        }
        .task(id: "\(index)-\(phase)-\(reduced)") {
            guard phase == .active, !reduced, items.count > 1, !UIAccessibility.isVoiceOverRunning else { return }
            try? await Task.sleep(nanoseconds: 7_000_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.48)) { index = (index + 1) % items.count }
        }
    }

    private func slide(_ item: SeriesCard) -> some View {
        ZStack(alignment: .bottomLeading) {
            if let banner = item.bannerUrl, banner != item.coverUrl {
                RemoteArtwork(url: api.url(banner))
            } else {
                LinearGradient(colors: [MWTheme.surface, MWTheme.background], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            LinearGradient(colors: [MWTheme.background.opacity(0.35), MWTheme.background.opacity(0.88)], startPoint: .top, endPoint: .bottom)
            HStack(alignment: .center, spacing: 15) {
                RemoteArtwork(url: api.url(item.coverUrl), fit: true) { color in
                colors[item.id] = color
                if items.indices.contains(index), items[index].id == item.id { tint = color }
                }.frame(width: vertical == .compact ? 94 : 118, height: vertical == .compact ? 141 : 177)
                    .background(MWTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 9) {
                Text(item.topics.prefix(3).joined(separator: "  •  ")).font(.caption.bold()).foregroundStyle(MWTheme.mint)
                    .lineLimit(2)
                Text(item.title).font(.system(size: 22,weight: .semibold))
                    .lineLimit(3).minimumScaleFactor(0.8)
                if let number = api.latestNumber(item.id) {
                    Text("Bölüm \(number.formatted())").font(.caption).foregroundStyle(MWTheme.muted)
                }
                HStack(spacing: 8) {
                    NavigationLink(value: item) {
                        Label("İncele", systemImage: "book.fill").font(.caption.bold())
                            .padding(.horizontal,12).frame(height: 42).background(MWTheme.accent, in: RoundedRectangle(cornerRadius: 10))
                    }.buttonStyle(.plain)
                    SaveButton(item: item)
                }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(16).padding(.top, 28)
        }.overlay(alignment: .topLeading) {
            Label("VİTRİN", systemImage: "sparkles").font(.caption2.bold()).tracking(1.2)
                .padding(8).background(.black.opacity(0.52), in: Capsule()).padding(12)
        }
    }
}
