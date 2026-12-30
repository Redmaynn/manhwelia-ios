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
            Text("Manhwelia").font(MWType.section).tracking(-0.5).lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}

struct SaveButton: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @EnvironmentObject private var api: ManhweliaAPI
    let item: SeriesCard
    var body: some View {
        let saved = api.favoriteIDs.contains(item.id)
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            api.toggleLocalFavorite(item.id)
        } label: {
            Image(systemName: saved ? "bookmark.fill" : "bookmark")
                .font(MWType.card).foregroundStyle(saved ? MWTheme.lavender : Color.white)
                .frame(width: 44,height: 44).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 12))
        }.animation(reduced ? nil:MWTheme.motion,value:saved).buttonStyle(PressFeedback()).disabled(api.pendingFavoriteIDs.contains(item.id)).accessibilityLabel(saved ? "Kütüphaneden çıkar" : "Kütüphaneye ekle")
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
                            .font(MWType.chapter).foregroundStyle(MWTheme.gold)
                            .padding(6).background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 6)).padding(6)
                    }
                }
            Text(item.title).font(MWType.card).lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.leading)
            HStack(spacing: 4) {
                if let number = api.latestNumber(item.id) {
                    Text("Bölüm \(number.formatted())").font(MWType.chapter).lineLimit(1)
                }
                Spacer(minLength: 2)
                if api.favoriteIDs.contains(item.id) {
                    Image(systemName: "bookmark.fill").font(MWType.chapter).foregroundStyle(MWTheme.mint)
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
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @Environment(\.verticalSizeClass) private var vertical
    @Environment(\.horizontalSizeClass) private var horizontal
    @ScaledMetric(relativeTo:.body) private var extraHeight:CGFloat=110
    @State private var index = 0
    @State private var visible = false
    @State private var paused = false
    let items: [(banner: SpotlightBanner, series: SeriesCard)]
    let settings: SpotlightSettings
    @Binding var tint: Color

    var body: some View {
        VStack(spacing: 5) {
            TabView(selection: $index) {
                ForEach(items.indices, id: \.self) { i in
                    Group {
                        if abs(i - index) <= 1 || (index == items.count - 1 && i == 0) || (index == 0 && i == items.count - 1) {
                            SpotlightSlide(banner: items[i].banner, item: items[i].series)
                        } else {
                            MWTheme.surface
                        }
                    }.tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .simultaneousGesture(TapGesture().onEnded { paused = true })
            .frame(height: (vertical == .compact ? 260 : (horizontal == .regular ? 480 : 386)) + max(0,extraHeight-110)*2)

            if items.count > 1 {
                HStack(spacing: 6) {
                    ForEach(items.indices, id: \.self) { i in
                        Button {
                            paused = true
                            withAnimation(reduced ? nil : .easeInOut(duration: 0.22)) { index = i }
                        } label: {
                            Capsule().fill(index == i ? MWTheme.purple : MWTheme.muted.opacity(0.45))
                                .frame(width: index == i ? 23 : 6, height: 5)
                                .frame(minWidth: 15, minHeight: 28)
                        }.buttonStyle(.plain).accessibilityLabel("Vitrin \(i + 1)")
                    }
                    Button { paused.toggle() } label: {
                        Image(systemName: paused ? "play.fill" : "pause.fill").font(MWType.chapter)
                            .frame(width: 32, height: 28)
                    }.accessibilityLabel(paused ? "Otomatik geçişi başlat" : "Otomatik geçişi durdur")
                }
            }
        }

        .simultaneousGesture(DragGesture(minimumDistance: 8).onChanged { value in
            if abs(value.translation.width) > abs(value.translation.height) { paused = true }
        })
        .onAppear { visible = true }
        .onDisappear { visible = false }
        .onChange(of: index) { _ in tint = MWTheme.purple }
        .task(id: "\(index)-\(phase)-\(reduced)-\(visible)-\(paused)") {
            guard visible, !paused, phase == .active, !reduced, items.count > 1, !UIAccessibility.isVoiceOverRunning else { return }
            try? await Task.sleep(nanoseconds: UInt64(settings.interval) * 1_000_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.22)) { index = (index + 1) % items.count }
        }
    }
}

struct SpotlightSlide: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let banner: SpotlightBanner
    let item: SeriesCard
    var interactive = true
    var localImage: UIImage? = nil
    var localLogo: UIImage? = nil

    private var imageURL: URL? { api.url(banner.image.isEmpty ? (item.bannerUrl ?? item.coverUrl) : banner.image) }
    private var title: String { banner.title.isEmpty ? item.title : banner.title }
    private var description: String { banner.description.isEmpty ? item.description ?? "" : banner.description }
    private var alignment: HorizontalAlignment {
        switch banner.titlePosition { case "center": return .center; case "trailing": return .trailing; default: return .leading }
    }
    private var textAlignment: TextAlignment {
        switch banner.titlePosition { case "center": return .center; case "trailing": return .trailing; default: return .leading }
    }
    private var buttonAlignment: Alignment {
        switch banner.buttonPosition { case "center": return .center; case "trailing": return .trailing; default: return .leading }
    }
    private var gradientStart: UnitPoint {
        switch banner.gradient { case "leading": return .leading; case "trailing": return .trailing; default: return .bottom }
    }
    private var gradientEnd: UnitPoint {
        switch banner.gradient { case "leading": return .trailing; case "trailing": return .leading; default: return .top }
    }
    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 280
            let artHeight = compact ? geo.size.height : min(geo.size.height * 0.64,geo.size.width * 0.64)
            ZStack(alignment: .bottom) {
                MWTheme.background
                Group {
                if let localImage {
                    SpotlightCrop(image: localImage, focusX: banner.focusX, focusY: banner.focusY, zoom: banner.zoom)
                } else {
                    RemoteArtwork(url: imageURL, fallback: api.url(item.coverUrl), focusX: banner.focusX, focusY: banner.focusY, zoom: banner.zoom)
                }
                }.frame(width:geo.size.width,height:artHeight).clipped()
                    .mask(LinearGradient(stops:[.init(color:.white,location:0.32),.init(color:.white.opacity(0.12),location:0.76),.init(color:.clear,location:1)],startPoint:.top,endPoint:.bottom))
                    .frame(height:geo.size.height,alignment:.top)
                LinearGradient(colors: [MWTheme.background.opacity(banner.shade), MWTheme.soft.opacity(banner.shade * 0.35), .clear], startPoint: gradientStart, endPoint: gradientEnd)
                LinearGradient(colors: [.clear,.clear,MWTheme.background.opacity(0.95)], startPoint:.top,endPoint:.bottom)
                VStack(alignment: alignment, spacing: compact ? 4 : 7) {
                    if !banner.tag.isEmpty {
                        Label(banner.tag,systemImage:"sparkle").font(MWType.chapter).foregroundStyle(MWTheme.lavender)
                            .padding(.horizontal, 8).padding(.vertical, 4).background(.black.opacity(0.52), in: Capsule())
                    }
                    if let localLogo {
                        Image(uiImage: localLogo).resizable().scaledToFit().frame(maxWidth: 150, maxHeight: 36)
                    } else if !banner.logo.isEmpty {
                        RemoteArtwork(url: api.url(banner.logo), fit: true).frame(width: 150, height: 36)
                    }
                    Text(title).font(MWType.spotlight(compact ? min(25, banner.titleSize) : banner.titleSize))
                        .tracking(-0.65).shadow(color:.black.opacity(0.6),radius:5,y:2).foregroundStyle(Color.spotlightHex(banner.titleColor)).lineLimit(2).minimumScaleFactor(0.74)
                        .multilineTextAlignment(textAlignment)
                    HStack(spacing: 7) {
                        if banner.showRating, let rating = item.ratingAvg {
                            Label(rating.formatted(.number.precision(.fractionLength(1))), systemImage: "star.fill").foregroundStyle(MWTheme.gold)
                        }
                        if let kind = item.type, !kind.isEmpty { Text(kind).foregroundStyle(MWTheme.lavender) }
                        if let status = item.status, !status.isEmpty { Text(status) }
                        if banner.showChapter, let number = api.latestNumber(item.id) { Text("Bölüm \(number.formatted())") }
                    }.font(MWType.chapter).lineLimit(1).minimumScaleFactor(0.75)
                    if banner.showGenres && !item.topics.isEmpty {
                        Text(item.topics.prefix(3).joined(separator: " · ")).font(MWType.chapter).lineLimit(1)
                    }
                    if banner.showDescription && !compact && !description.isEmpty {
                        Text(description).font(MWType.secondary).foregroundStyle(MWTheme.lavender).lineSpacing(2).lineLimit(2).multilineTextAlignment(textAlignment)
                    }
                    HStack(spacing: 7) {
                        if interactive {
                            if banner.kind=="promo",banner.destination=="external",let link=URL(string:banner.externalUrl ?? ""),link.scheme=="https"{Link(destination:link){primary}.buttonStyle(.plain)}else{NavigationLink{ShowcaseReader(item:item,targetID:banner.destination=="chapter" ? banner.chapterId:nil)}label:{primary}.buttonStyle(.plain)}
                            if banner.showFavorite { SaveButton(item: item) }
                            if banner.showDetails {
                                NavigationLink(value: item) { detailLabel }.buttonStyle(.plain)
                            }
                        } else {
                            primary
                            if banner.showFavorite { Image(systemName: "bookmark").frame(width: 44,height: 44).background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 9)) }
                            if banner.showDetails { detailLabel }
                        }
                    }.frame(maxWidth: .infinity, alignment: buttonAlignment)
                }
                .foregroundStyle(.white).frame(maxWidth: .infinity, alignment: banner.titlePosition == "leading" ? .leading : (banner.titlePosition == "trailing" ? .trailing : .center))
                .padding(.horizontal,16).padding(.bottom,10).padding(.top,28)
                .background(LinearGradient(colors:[.clear,MWTheme.background.opacity(0.81),MWTheme.background],startPoint:.top,endPoint:.bottom))
            }.frame(width: geo.size.width,height: geo.size.height).clipped()
        }
    }
    private var primary: some View {
        Label(banner.buttonText, systemImage: "play.fill").font(MWType.button).lineLimit(1).minimumScaleFactor(0.72)
            .padding(.horizontal,16).frame(maxWidth:banner.buttonPosition == "leading" ? .infinity:nil,minHeight:46)
            .background(LinearGradient(colors:[Color.spotlightHex(banner.accent, fallback: MWTheme.primary),Color.spotlightHex(banner.accent, fallback: MWTheme.primary).opacity(0.78)],startPoint:.leading,endPoint:.trailing), in: RoundedRectangle(cornerRadius: 9))
    }
    private var detailLabel: some View {
        Image(systemName:"info.circle").font(.system(size:MWTheme.iconSize,weight:.medium)).frame(width:44,height:44).accessibilityLabel("Seri hakkında")
            .background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct SpotlightCrop: View {
    let image: UIImage
    let focusX: Double
    let focusY: Double
    let zoom: Double
    var body: some View {
        GeometryReader { geo in
            let ratio = image.size.width / max(1,image.size.height)
            let width = max(geo.size.width, geo.size.height * ratio) * CGFloat(zoom)
            let height = width / max(0.01,ratio)
            Image(uiImage: image).resizable().frame(width: width, height: height)
                .position(x: geo.size.width / 2 + CGFloat(0.5-focusX)*(width-geo.size.width), y: geo.size.height / 2 + CGFloat(0.5-focusY)*(height-geo.size.height))
        }.clipped()
    }
}

private struct ShowcaseReader: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let item: SeriesCard
    var targetID:Int? = nil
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
                    Button("Tekrar dene") { retry += 1 }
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
                target = targetID.flatMap{chosen in chapters.first{Int($0.id)==chosen}} ?? chapters.first { $0.id == recent?.chapterId } ?? chapters.last
                if target == nil { message = "Henüz yayımlanmış bölüm yok." }
            } catch { if !Task.isCancelled { message = error.localizedDescription } }
        }
    }
}
