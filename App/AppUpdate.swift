import SwiftUI
import Foundation

struct PublishedBuild: Codable, Identifiable {
    let build: Int
    let bytes: Int
    var id: Int { build }
    var download: URL { URL(string:"https://manhwelia.com/downloads/manhwelia-unsigned.ipa?v=\(build)")! }

    func eligible(_ installed:Int, deferred:Int, until:Date, now:Date) -> Bool {
        installed > 0 && build > installed && bytes > 0 &&
        (deferred != build || until <= now || until.timeIntervalSince(now) > 86400)
    }
    func matches(_ response:HTTPURLResponse) -> Bool {
        response.statusCode == 200 && response.url == download &&
        response.mimeType == "application/octet-stream" && response.expectedContentLength == Int64(bytes)
    }
}

@MainActor
final class UpdateCheck: ObservableObject {
    @Published var offer: PublishedBuild?
    private var nextCheck = Date.distantPast
    private var checking = false
    private let defaults = UserDefaults.standard
    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.timeoutIntervalForResource = 10
        return URLSession(configuration:config)
    }()

    func check() async {
        guard !defaults.bool(forKey:"mw-silence-updates"), !checking, offer == nil, nextCheck <= Date(),
              let raw = Bundle.main.infoDictionary?["CFBundleVersion"] as? String,
              let installed = Int(raw), installed > 0 else { return }
        checking = true
        defer { checking = false }
        nextCheck = Date().addingTimeInterval(900)
        do {
            let url = URL(string:"https://manhwelia.com/downloads/ios-release.json")!
            let (data, response) = try await session.data(from:url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  http.url == url, data.count <= 1024 else { return }
            let item = try JSONDecoder().decode(PublishedBuild.self,from:data)
            let until = Date(timeIntervalSince1970:defaults.double(forKey:"mw-update-until"))
            guard item.eligible(installed,deferred:defaults.integer(forKey:"mw-update-deferred"),until:until,now:Date()) else {
                nextCheck = min(Date().addingTimeInterval(21600), until > Date() ? until : .distantFuture)
                return
            }
            var request = URLRequest(url:item.download)
            request.httpMethod = "HEAD"
            let (_, headers) = try await session.data(for:request)
            guard let result = headers as? HTTPURLResponse, item.matches(result) else { return }
            nextCheck = Date().addingTimeInterval(21600)
            offer = item
        } catch { /* Offline reading remains available. */ }
    }

    func remindTomorrow(_ item: PublishedBuild) {
        defaults.set(item.build,forKey:"mw-update-deferred")
        defaults.set(Date().addingTimeInterval(86400).timeIntervalSince1970,forKey:"mw-update-until")
    }
}
