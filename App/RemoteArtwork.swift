import SwiftUI
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO

enum ArtworkFailure: Error { case downloadLimit }

@MainActor
final class ArtworkCache {
    static let shared = ArtworkCache()
    private var pending: [String: Task<UIImage, Error>] = [:]
    private let images = NSCache<NSString, UIImage>()
    private let cdnSession: URLSession
    private let privateSession: URLSession
    private let publicURLCache: URLCache
    private var pausePrefetchUntil = Date.distantPast
    private let ratios = NSCache<NSString, NSNumber>()

    private init() {
        images.totalCostLimit = 48 * 1024 * 1024
        let publicConfig = URLSessionConfiguration.default
        publicURLCache = URLCache(memoryCapacity: 12 * 1024 * 1024, diskCapacity: 100 * 1024 * 1024, diskPath: "manhwelia-public-artwork")
        publicConfig.urlCache = publicURLCache
        ratios.countLimit = 600
        publicConfig.requestCachePolicy = .useProtocolCachePolicy
        publicConfig.httpShouldSetCookies = false
        publicConfig.httpCookieStorage = nil
        publicConfig.httpMaximumConnectionsPerHost = 4
        cdnSession = URLSession(configuration: publicConfig)

        let privateConfig = URLSessionConfiguration.ephemeral
        privateConfig.httpCookieStorage = .shared
        privateConfig.urlCache = nil
        privateConfig.requestCachePolicy = .reloadIgnoringLocalCacheData
        privateConfig.httpMaximumConnectionsPerHost = 3
        privateSession = URLSession(configuration: privateConfig)
    }

    private func publicArtwork(_ url: URL) -> Bool {
        guard url.scheme == "https", url.user == nil, url.password == nil, url.port == nil, url.query == nil else { return false }
        if url.host == "cdn.manhwelia.com" {
            return ["/chapters/", "/covers/", "/banners/", "/avatars/", "/badges/"].contains { url.path.hasPrefix($0) }
        }
        return url.host == "manhwelia.com" && ["/uploads/covers/", "/kapaklar/"].contains { url.path.hasPrefix($0) }
    }

    func cachedCover(_ url: URL) -> UIImage? {
        for suffix in ["|thumbnail", "|original"] {
            if let image = images.object(forKey: (url.absoluteString + suffix) as NSString) { return image }
        }
        return nil
    }

    func image(from url: URL, thumbnail: Bool = false) async throws -> UIImage {
        guard publicArtwork(url) else { return try await download(url, thumbnail: thumbnail) }
        let key = url.absoluteString + (thumbnail ? "|thumbnail" : "|original")
        if let cached = images.object(forKey: key as NSString) { return cached }
        if let task = pending[key] { return try await task.value }
        let task = Task { try await self.download(url, thumbnail: thumbnail) }
        pending[key] = task
        defer { pending[key] = nil }
        return try await task.value
    }

    func clearPublicCache() {
        images.removeAllObjects()
        publicURLCache.removeAllCachedResponses()
        ratios.removeAllObjects()
    }

    func aspectRatio(for url: URL) -> CGFloat? {
        ratios.object(forKey: url.absoluteString as NSString).map { CGFloat($0.doubleValue) }
    }

    func prefetchPublicPages(_ urls: [URL]) async {
        for url in urls.prefix(2) where publicArtwork(url) {
            guard !Task.isCancelled, Date() >= pausePrefetchUntil else { return }
            _ = try? await image(from: url)
        }
    }

    private func download(_ url: URL, thumbnail: Bool) async throws -> UIImage {
        let isPublic = publicArtwork(url)
        let (data, response) = try await (isPublic ? cdnSession : privateSession).data(from: url)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if http.statusCode == 403, data.count < 4096,
           let json = try? JSONSerialization.jsonObject(with: data) as? [String:Any],
           json["code"] as? String == "download_cap_exceeded" {
            pausePrefetchUntil = Date().addingTimeInterval(300)
            throw ArtworkFailure.downloadLimit
        }
        guard (200..<300).contains(http.statusCode) else { throw URLError(.badServerResponse) }
        let image = try await Task.detached(priority: .utility) {
            try Self.decode(data, thumbnail: thumbnail)
        }.value
        if !thumbnail, image.size.height > 0 {
            ratios.setObject(NSNumber(value: Double(image.size.width / image.size.height)), forKey: url.absoluteString as NSString)
        }
        let cacheControl = http.value(forHTTPHeaderField: "Cache-Control")?.lowercased() ?? ""
        if isPublic, let finalURL = http.url, publicArtwork(finalURL), !cacheControl.contains("no-store") && !cacheControl.contains("private") && !cacheControl.contains("no-cache") {
            let cost = image.cgImage.map { $0.bytesPerRow * $0.height } ?? Int(image.size.width * image.size.height * 4)
            let key = url.absoluteString + (thumbnail ? "|thumbnail" : "|original")
            if cost < 24 * 1024 * 1024 { images.setObject(image, forKey: key as NSString, cost: cost) }
        }
        return image
    }

    nonisolated private static func pixelBound(_ source:CGImageSource)->Int{
        guard let p=CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [CFString:Any],let w=p[kCGImagePropertyPixelWidth] as? Double,let h=p[kCGImagePropertyPixelHeight] as? Double,w>0,h>0 else{return 4096}
        return Int(min(16384,max(w,h)*min(1,sqrt(8000000/(w*h)))))
    }
    nonisolated private static func decode(_ data: Data, thumbnail: Bool) throws -> UIImage {
        let image: UIImage?
        if let source = CGImageSourceCreateWithData(data as CFData, nil),
           let decoded = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: thumbnail ? 1200 : Self.pixelBound(source)
           ] as CFDictionary) {
            image = UIImage(cgImage: decoded)
        } else { image = UIImage(data: data) }
        guard let image else { throw URLError(.cannotDecodeContentData) }
        return image
    }
}

struct RemoteArtwork: View {
    private static let context = CIContext()
    let url: URL?
    var fallback: URL? = nil
    var fit = false
    var trimCoverBars = false
    var focusX = 0.5
    var focusY = 0.5
    var zoom = 1.0
    var onColor: ((Color) -> Void)? = nil
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @State private var image: UIImage?
    @State private var failed = false
    @State private var retry = 0

    var body: some View {
        GeometryReader { geo in
            if let image {
                ZStack {
                    if fit { MWTheme.surface }
                    if fit {
                        Image(uiImage: image).resizable().scaledToFit().frame(width: geo.size.width, height: geo.size.height)
                    } else {
                        SpotlightCrop(image: image, focusX: focusX, focusY: focusY, zoom: zoom)
                    }
                }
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
                let result: UIImage
                do { result = try await ArtworkCache.shared.image(from: url, thumbnail: true) }
                catch {
                    guard !Task.isCancelled, let fallback, fallback != url else { throw error }
                    result = try await ArtworkCache.shared.image(from: fallback, thumbnail: true)
                }
                guard !Task.isCancelled else { return }
                let display = trimCoverBars ? await Task.detached(priority: .utility) { CoverBars.trim(result) }.value : result
                guard !Task.isCancelled else { return }
                withAnimation(reducedMotion ? nil : .easeOut(duration: 0.18)) { image = display }
                if let onColor, let input = CIImage(image: result) {
                    let filter = CIFilter.areaAverage()
                    filter.inputImage = input
                    filter.extent = input.extent
                    if let output = filter.outputImage {
                        var pixel = [UInt8](repeating: 0, count: 4)
                        pixel.withUnsafeMutableBytes { buffer in
                            if let address = buffer.baseAddress {
                                Self.context.render(output, toBitmap: address, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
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
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var pulse=false
    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(LinearGradient(colors: [MWTheme.surface, MWTheme.surface.opacity(0.65)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .opacity(pulse && !reduced ? 0.58:1)
            .onAppear { if !reduced {withAnimation(.easeInOut(duration:0.95).repeatForever(autoreverses:true)){pulse=true}} }
            .accessibilityLabel("Yükleniyor")
    }
}
