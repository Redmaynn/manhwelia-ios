import SwiftUI
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

@MainActor
final class ArtworkCache {
    static let shared = ArtworkCache()
    private let images = NSCache<NSURL, UIImage>()
    private init() { images.totalCostLimit = 48 * 1024 * 1024 }

    func image(from url: URL) async throws -> UIImage {
        if let cached = images.object(forKey: url as NSURL) { return cached }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let image = UIImage(data: data) else { throw URLError(.cannotDecodeContentData) }
        let cacheControl = http.value(forHTTPHeaderField: "Cache-Control")?.lowercased() ?? ""
        if !url.path.hasPrefix("/api/") && !cacheControl.contains("no-store") && !cacheControl.contains("private") {
            let cost = Int(image.size.width * image.size.height * 4)
            if cost < 24 * 1024 * 1024 { images.setObject(image, forKey: url as NSURL, cost: cost) }
        }
        return image
    }
}

struct RemoteArtwork: View {
    let url: URL?
    var fit = false
    var onColor: ((Color) -> Void)? = nil
    @State private var image: UIImage?
    @State private var failed = false
    @State private var retry = 0

    var body: some View {
        GeometryReader { geo in
            if let image {
                Image(uiImage: image).resizable()
                    .aspectRatio(contentMode: fit ? .fit : .fill)
                    .frame(width: geo.size.width, height: geo.size.height).clipped()
            } else if failed || url == nil {
                ZStack {
                    MWTheme.surface
                    if url != nil {
                        Button { retry += 1 } label: {
                            Image(systemName: "arrow.clockwise").foregroundStyle(MWTheme.purple)
                        }.accessibilityLabel("Görseli yeniden yükle")
                    } else { Image(systemName: "book.closed").foregroundStyle(MWTheme.muted) }
                }
            } else {
                ArtworkSkeleton()
            }
        }
        .task(id: "\(url?.absoluteString ?? "")-\(retry)") {
            image = nil
            failed = false
            guard let url else { return }
            do {
                let result = try await ArtworkCache.shared.image(from: url)
                guard !Task.isCancelled else { return }
                image = result
                if let onColor, let input = CIImage(image: result) {
                    let filter = CIFilter.areaAverage()
                    filter.inputImage = input
                    filter.extent = input.extent
                    if let output = filter.outputImage {
                        var pixel = [UInt8](repeating: 0, count: 4)
                        pixel.withUnsafeMutableBytes { buffer in
                            if let address = buffer.baseAddress {
                                CIContext().render(output, toBitmap: address, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
                            }
                        }
                        onColor(Color(red: Double(pixel[0])/255, green: Double(pixel[1])/255, blue: Double(pixel[2])/255))
                    }
                }
            } catch { if !Task.isCancelled { failed = true } }
        }
    }
}

struct ArtworkSkeleton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glowing = false
    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(MWTheme.surface.opacity(glowing ? 0.55 : 1))
            .onAppear {
                if !reduceMotion { withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { glowing = true } }
            }
            .accessibilityLabel("Yükleniyor")
    }
}
