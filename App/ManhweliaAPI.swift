import Foundation
import Combine

enum ManhweliaError: LocalizedError {
    case invalidURL
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "İstek adresi oluşturulamadı."
        case .server(let message): return message
        }
    }
}

@MainActor
final class ManhweliaAPI: ObservableObject {
    static let shared = ManhweliaAPI()
    static let origin = URL(string: "https://manhwelia.com")!

    @Published private(set) var user: AuthUser?
    @Published private(set) var csrfToken: String?
    @Published private(set) var authChecked = false
    @Published private(set) var authCapabilities: AuthCapabilities?
    @Published private(set) var favoriteIDs = Set(UserDefaults.standard.stringArray(forKey: "mw-favorites") ?? [])
    @Published private(set) var offlineCatalog = false
    @Published private(set) var canManageSpotlight = false
    private var spotlightCache: (date: Date, value: SpotlightConfiguration)?
    private var spotlightRequest: Task<SpotlightConfiguration, Error>?

    private let session: URLSession
    private let decoder = JSONDecoder()
    private var catalog: [PagesSeries] = []
    private var catalogDate = Date.distantPast
    private var catalogRequest: Task<[PagesSeries], Error>?
    private var chapterLists: [Int: (date: Date, rows: [PagesChapter])] = [:]
    private var chapterRequests: [Int: Task<[PagesChapter], Error>] = [:]
    private struct CatalogSnapshot: Codable { let date: Date; let rows: [PagesSeries] }
    private var catalogFile: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("mw-public-catalog-v1.json")
    }

    private func catalogRows() async throws -> [PagesSeries] {
        if Date().timeIntervalSince(catalogDate) < (offlineCatalog ? 30 : 120) { return catalog }
        if let catalogRequest { return try await catalogRequest.value }
        let task = Task<[PagesSeries], Error> { try await fetchCatalog() }
        catalogRequest = task
        defer { catalogRequest = nil }
        return try await task.value
    }

    private func fetchCatalog() async throws -> [PagesSeries] {
        do {
            let rows: [PagesSeries] = try await request("/api/series?home=1")
            catalog = rows; catalogDate = Date(); offlineCatalog = false
            if let file = catalogFile, let data = try? JSONEncoder().encode(CatalogSnapshot(date: Date(), rows: rows)), data.count <= 2 * 1024 * 1024 {
                try? data.write(to: file, options: .atomic)
            }
            return rows
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed].contains(error.code) {
            guard let file = catalogFile, let data = try? Data(contentsOf: file), data.count <= 2 * 1024 * 1024,
                  let snapshot = try? JSONDecoder().decode(CatalogSnapshot.self, from: data), Date().timeIntervalSince(snapshot.date) < 86400 else { throw error }
            catalog = snapshot.rows; catalogDate = Date(); offlineCatalog = true
            return catalog
        }
    }

    private init() {
        let config = URLSessionConfiguration.default
        config.httpCookieStorage = HTTPCookieStorage.shared
        config.httpShouldSetCookies = true
        config.httpCookieAcceptPolicy = .always
        config.urlCache = nil
        config.waitsForConnectivity = false
        config.timeoutIntervalForRequest = 25
        config.timeoutIntervalForResource = 90
        session = URLSession(configuration: config)
        decoder.keyDecodingStrategy = .convertFromSnakeCase
    }

    func url(_ value: String?) -> URL? {
        guard let value, !value.isEmpty else { return nil }
        if let absolute = URL(string: value), absolute.scheme != nil {
            return absolute.scheme?.lowercased() == "https" ? absolute : nil
        }
        return URL(string: value, relativeTo: Self.origin)?.absoluteURL
    }

    func loadSession() async {
        defer { authChecked = true }
        do {
            let response: AuthResponse = try await request("/api/auth/me")
            user = response.user
            csrfToken = response.csrfToken
            authCapabilities = response.authCapabilities
            await checkSpotlightAccess()
        } catch {
            user = nil
            csrfToken = nil
            authCapabilities = nil
            canManageSpotlight = false
        }
    }

    func login(identifier: String, password: String, totpCode: String?, turnstileToken: String?) async throws -> Bool {
        var body: [String: Any] = ["identifier": identifier, "password": password]
        if let totpCode, !totpCode.isEmpty { body["totpCode"] = totpCode }
        if let turnstileToken, !turnstileToken.isEmpty { body["turnstileToken"] = turnstileToken }
        let response: LoginResponse = try await request("/api/auth/login", method: "POST", body: body)
        if response.requiresTwoFactor == true { return false }
        csrfToken = response.csrfToken
        user = response.user
        if user == nil { await loadSession() } else { await checkSpotlightAccess() }
        return user != nil
    }

    func register(username: String, email: String, password: String, turnstileToken: String?) async throws {
        var body: [String: Any] = ["username": username, "email": email, "password": password, "language": "tr"]
        if let turnstileToken, !turnstileToken.isEmpty { body["turnstileToken"] = turnstileToken }
        let response: LoginResponse = try await request("/api/auth/register", method: "POST", body: body)
        csrfToken = response.csrfToken
        user = response.user
        await loadSession()
    }

    func logout() async {
        do { let _: EmptyResponse = try await request("/api/auth/logout", method: "POST", body: [:]) } catch { }
        HTTPCookieStorage.shared.cookies?.filter { $0.domain.contains("manhwelia.com") }.forEach {
            HTTPCookieStorage.shared.deleteCookie($0)
        }
        user = nil
        canManageSpotlight = false
        csrfToken = nil
    }

    func series(page: Int = 1, query: String = "", sort: String = "updated") async throws -> SeriesPage {
        let rows = try await catalogRows()
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var filtered = rows.filter { term.isEmpty || $0.title.localizedCaseInsensitiveContains(term) }
        switch sort {
        case "popular": filtered.sort { ($0.views ?? 0) > ($1.views ?? 0) }
        case "alpha": filtered.sort { $0.title.localizedCompare($1.title) == .orderedAscending }
        case "newest": filtered.sort { $0.id > $1.id }
        default: filtered.sort { ($0.lastTrDate ?? "") > ($1.lastTrDate ?? "") }
        }
        let start = min(filtered.count, max(0, page - 1) * 24)
        return SeriesPage(items: filtered.dropFirst(start).prefix(24).map(\.card), total: filtered.count, page: page, totalPages: max(1, (filtered.count + 23) / 24))
    }

    func refreshCatalog() { catalogDate = .distantPast; chapterLists.removeAll() }

    func latestNumber(_ id: String) -> Double? {
        catalog.first { String($0.id) == id }?.lastTrNumber
    }

    func latestDate(_ id: String) -> String? {
        catalog.first { String($0.id) == id }?.lastTrDate
    }

    func discover() async throws -> [SeriesCard] {
        try await catalogRows().sorted { ($0.lastTrDate ?? "") > ($1.lastTrDate ?? "") }.map(\.card)
    }

    func home() async throws -> HomePayload {
        let rows = try await catalogRows()
        let popular = rows.filter { ($0.views ?? 0) > 0 }.sorted { ($0.views ?? 0) > ($1.views ?? 0) }.map(\.card)
        let latest = rows.sorted { ($0.lastTrDate ?? "") > ($1.lastTrDate ?? "") }.map(\.card)
        let picks = rows.filter { ($0.spotlightRank ?? 0) > 0 }.sorted {
            ($0.spotlightRank ?? 0, -$0.id) < ($1.spotlightRank ?? 0, -$1.id)
        }.map(\.card)
        let weekly = rows.filter { ($0.weeklyReads ?? 0) > 0 }.sorted { ($0.weeklyReads ?? 0) > ($1.weeklyReads ?? 0) }.map(\.card)
        let featured = picks.isEmpty ? (popular.count >= 3 ? popular : latest) : picks
        return HomePayload(featured: Array(featured.prefix(5)), trending: Array(weekly.prefix(10)), popular: Array(popular.prefix(12)), latest: Array(latest.prefix(16)), newSeries: Array(rows.sorted { $0.id > $1.id }.prefix(12).map(\.card)), editorsPicks: Array(picks.prefix(12)), announcements: nil)
    }

    func comments(targetType: String, targetId: String, sort: String = "newest") async throws -> [CommunityComment] {
        guard let id = Int(targetId), id > 0 else { throw ManhweliaError.invalidURL }
        let kind = targetType == "chapter" ? "chapters" : "series"
        let order = sort == "oldest" ? "old" : (sort == "top" ? "top" : "new")
        let result: PagesComments = try await request("/api/community/\(kind)/\(id)/comments?sort=\(order)")
        return result.items.map(\.comment)
    }

    func reactToComment(id: String, reaction: String) async throws {
        guard reaction == "like" || reaction == "unlike" else { return }
        let _: EmptyResponse = try await request("/api/community/comments/\(id)/like", method: "POST", body: ["liked": reaction == "like"])
    }

    func updateProfile(displayName: String, bio: String, themeColor: String) async throws {
        let _: EmptyResponse = try await request("/api/profile", method: "PATCH", body: [
            "displayName": displayName, "bio": bio,
        ])
        await loadSession()
    }

    func editableProfile(username: String) async throws -> EditableProfile {
        let response: AuthResponse = try await request("/api/profile")
        return EditableProfile(displayName: response.user?.displayName, bio: response.user?.bio, themeColor: nil)
    }

    func notifications() async throws -> NotificationsPayload { try await request("/api/users/notifications") }

    func markNotificationRead(id: String) async throws {
        let _: EmptyResponse = try await request("/api/users/notifications/\(id)/read", method: "POST", body: [:])
    }

    func markAllNotificationsRead() async throws {
        let _: EmptyResponse = try await request("/api/users/notifications/read-all", method: "POST", body: [:])
    }

    func submitSupport(email: String, category: String, subject: String, message: String, turnstileToken: String?) async throws {
        guard user != nil else { throw ManhweliaError.server("Destek talebi göndermek için giriş yap.") }
        let body: [String: Any] = ["kind": "support", "category": category, "title": subject, "message": message, "language": "tr"]
        let _: EmptyResponse = try await request("/api/helpdesk/tickets", method: "POST", body: body)
    }

    func postComment(targetType: String, targetId: String, parentId: String?, body: String, isSpoiler: Bool) async throws {
        guard let id = Int(targetId), id > 0 else { throw ManhweliaError.invalidURL }
        let kind = targetType == "chapter" ? "chapters" : "series"
        var payload: [String: Any] = ["content": body, "spoiler": isSpoiler]
        if let parentId, let parent = Int(parentId) { payload["parentId"] = parent }
        let _: EmptyResponse = try await request("/api/community/\(kind)/\(id)/comments", method: "POST", body: payload)
    }

    func detail(slug: String) async throws -> SeriesDetail {
        guard let id = Int(slug), id > 0 else { throw ManhweliaError.invalidURL }
        let rows = try await catalogRows()
        guard let series = rows.first(where: { $0.id == id }) else { throw ManhweliaError.server("Seri bulunamadı.") }
        let chapters: [PagesChapter]
        if let cached = chapterLists[id], Date().timeIntervalSince(cached.date) < 60 {
            chapters = cached.rows
        } else if let pending = chapterRequests[id] {
            chapters = try await pending.value
        } else {
            let task = Task<[PagesChapter], Error> { try await request("/api/series/\(id)/chapters") }
            chapterRequests[id] = task
            defer { chapterRequests[id] = nil }
            chapters = try await task.value
            if chapterLists.count >= 32, let oldest = chapterLists.min(by: { $0.value.date < $1.value.date })?.key {
                chapterLists.removeValue(forKey: oldest)
            }
            chapterLists[id] = (Date(), chapters)
        }
        return SeriesDetail(series: series.card, chapters: chapters.sorted { $0.chapterNumber > $1.chapterNumber }.map { $0.chapter(seriesID: slug) }, userState: nil)
    }

    func reader(seriesSlug: String, chapterSlug: String) async throws -> ReaderPayload {
        guard let id = Int(chapterSlug), id > 0 else { throw ManhweliaError.invalidURL }
        let result: PagesReader = try await request("/api/reader/\(id)")
        try Task.checkCancellation()
        guard !result.pages.isEmpty else { throw ManhweliaError.server("Bölümde görüntülenebilir sayfa yok.") }
        let info = result.chapter
        let series = SeriesCard(id: String(info.seriesId), slug: String(info.seriesId), title: info.seriesTitle, description: nil, type: nil, status: nil, coverUrl: PagesSeries.image(info.seriesCover), bannerUrl: nil, ratingAvg: nil, ratingCount: nil, totalChapters: nil, genres: nil)
        let chapter = ReaderChapter(id: String(info.id), seriesId: String(info.seriesId), chapterNumber: info.chapterNumber, title: info.title ?? "", slug: String(info.id), pageCount: result.pages.count)
        let images = result.pages.sorted { $0.number < $1.number }.enumerated().map { index, page in ChapterImage(id: String(page.id), pageOrder: index + 1, url: page.url, width: nil, height: nil) }
        let local = UserDefaults.standard.integer(forKey: "mw-page-\(id)")
        let recent = ReadingHistoryItem(id: String(info.id), seriesId: series.id, seriesSlug: series.slug, seriesTitle: series.title, coverUrl: series.coverUrl, chapterId: chapter.id, chapterNumber: chapter.chapterNumber, chapterSlug: chapter.slug, chapterTitle: chapter.title)
        var history = localHistory().filter { $0.seriesId != series.id }
        history.insert(recent, at: 0)
        if let encoded = try? JSONEncoder().encode(Array(history.prefix(30))) {
            UserDefaults.standard.set(encoded, forKey: "mw-local-history")
        }
        return ReaderPayload(series: series, chapter: chapter, images: images, savedProgress: local > 0 ? SavedProgress(lastPage: local, scrollPercent: nil, isCompleted: nil) : nil, prevChapter: result.previous?.reference, nextChapter: result.next?.reference, allChapters: result.chapters.map(\.reference))
    }

    func localHistory() -> [ReadingHistoryItem] {
        guard let data = UserDefaults.standard.data(forKey: "mw-local-history") else { return [] }
        return (try? JSONDecoder().decode([ReadingHistoryItem].self, from: data)) ?? []
    }

    func toggleLocalFavorite(_ id: String) {
        if favoriteIDs.contains(id) { favoriteIDs.remove(id) } else { favoriteIDs.insert(id) }
        UserDefaults.standard.set(Array(favoriteIDs), forKey: "mw-favorites")
    }

    func savedSeries() async throws -> [SeriesCard] {
        try await catalogRows().filter { favoriteIDs.contains(String($0.id)) }.map(\.card)
    }

    func recommendations(for id: String? = nil) -> [SeriesCard] {
        let sourceIDs = id.map { [$0] } ?? (localHistory().map(\.seriesId) + Array(favoriteIDs))
        let genres = Set(catalog.filter { sourceIDs.contains(String($0.id)) }.flatMap { $0.card.genres ?? [] }.map(\.id)).subtracting(["Manhwa", "Manga", "Manhua"])
        guard !genres.isEmpty else { return [] }
        let candidates = catalog.filter { !sourceIDs.contains(String($0.id)) && !genres.isDisjoint(with: ($0.card.genres ?? []).map(\.id)) }
        func affinity(_ row: PagesSeries) -> Int {
            genres.intersection((row.card.genres ?? []).map(\.id)).count
        }
        return Array(candidates.sorted { affinity($0) > affinity($1) }.prefix(12).map(\.card))
    }

    func progress(for chapterID: String) -> Int {
        UserDefaults.standard.integer(forKey: "mw-page-\(chapterID)")
    }

    func progressFraction(for chapterID: String) -> Double {
        let total = UserDefaults.standard.integer(forKey: "mw-count-\(chapterID)")
        return total > 0 ? min(1, Double(progress(for: chapterID)) / Double(total)) : 0
    }

    func library() async throws -> LibraryPayload { try await request("/api/library") }

    func readingList(id: String) async throws -> ReadingListDetail { try await request("/api/library/lists/\(id)") }

    func createReadingList(name: String, description: String, isPublic: Bool) async throws {
        let _: EmptyResponse = try await request("/api/library/lists", method: "POST", body: [
            "name": name, "description": description, "isPublic": isPublic,
        ])
    }

    func deleteReadingList(id: String) async throws {
        let _: EmptyResponse = try await request("/api/library/lists/\(id)", method: "DELETE")
    }

    func addSeriesToList(listId: String, seriesId: String) async throws {
        let _: EmptyResponse = try await request("/api/library/lists/\(listId)/items", method: "POST", body: ["seriesId": seriesId])
    }

    func setFavorite(seriesId: String, isFavorite: Bool) async throws {
        let _: EmptyResponse = try await request("/api/library/favorites", method: "POST", body: [
            "seriesId": seriesId, "status": "reading", "isFavorite": isFavorite,
        ])
    }

    func rate(seriesId: String, score: Int) async throws {
        let _: EmptyResponse = try await request("/api/series/\(seriesId)/rate", method: "POST", body: ["score": score])
    }

    func saveReaderSettings(_ settings: ReaderPreferences) async throws {
        let _: EmptyResponse = try await request("/api/users/me/reader-settings", method: "PUT", body: [
            "mode": settings.mode, "direction": settings.direction, "imageWidth": settings.imageWidth,
            "zoom": settings.zoom, "brightness": settings.brightness, "gap": settings.gap,
            "bgColor": settings.bgColor, "autoScroll": settings.autoScroll,
            "autoScrollSpeed": settings.autoScrollSpeed, "preloadCount": settings.preloadCount,
        ])
    }

    func saveProgress(seriesId: String, chapterId: String, page: Int, pageCount: Int) async {
        UserDefaults.standard.set(page, forKey: "mw-page-\(chapterId)")
        UserDefaults.standard.set(pageCount, forKey: "mw-count-\(chapterId)")
    }

    func checkSpotlightAccess() async {
        canManageSpotlight = false
        guard user?.role == "founder", user?.id == "1" else { return }
        if let result: SpotlightCapability = try? await request("/api/admin/spotlight?capability=1") {
            canManageSpotlight = result.allowed && user?.id == "1" && user?.role == "founder"
        }
    }

    func publicSpotlight(force: Bool = false) async throws -> SpotlightConfiguration {
        if !force, let cached = spotlightCache, Date().timeIntervalSince(cached.date) < 60 { return cached.value }
        if let pending = spotlightRequest { return try await pending.value }
        let task = Task<SpotlightConfiguration, Error> { try await request("/api/spotlight?platform=mobile") }
        spotlightRequest = task
        defer { spotlightRequest = nil }
        let result = try await task.value
        spotlightCache = (Date(), result)
        return result
    }

    func studioSpotlight() async throws -> SpotlightConfiguration {
        try await request("/api/admin/spotlight")
    }

    func changeSpotlight(_ mutation: SpotlightMutation) async throws -> SpotlightConfiguration {
        guard canManageSpotlight else { throw ManhweliaError.server("Founder erişimi gerekli.") }
        let data = try JSONEncoder().encode(mutation)
        guard let body = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw ManhweliaError.invalidURL }
        let updated: SpotlightConfiguration = try await request("/api/admin/spotlight", method: "PATCH", body: body)
        spotlightCache = nil
        return updated
    }

    func uploadSpotlight(_ bytes: Data) async throws -> String {
        guard canManageSpotlight, !bytes.isEmpty, bytes.count <= 8 * 1024 * 1024 else { throw ManhweliaError.server("Geçersiz yükleme.") }
        guard let url = URL(string: "/api/admin/spotlight?upload=1", relativeTo: Self.origin)?.absoluteURL else { throw ManhweliaError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        req.setValue(Self.origin.absoluteString, forHTTPHeaderField: "Origin")
        if let csrfToken { req.setValue(csrfToken, forHTTPHeaderField: "X-CSRF-Token") }
        req.httpBody = bytes
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let message = (try? decoder.decode(ActionMessage.self, from: data).message) ?? "Görsel yüklenemedi."
            throw ManhweliaError.server(message)
        }
        return try decoder.decode(SpotlightUpload.self, from: data).url
    }

    private func request<T: Decodable>(_ path: String, method: String = "GET", body: [String: Any]? = nil) async throws -> T {
        guard let url = URL(string: path, relativeTo: Self.origin)?.absoluteURL else { throw ManhweliaError.invalidURL }
        return try await request(url, method: method, body: body)
    }

    private func request<T: Decodable>(_ url: URL, method: String = "GET", body: [String: Any]? = nil) async throws -> T {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(Self.origin.absoluteString, forHTTPHeaderField: "Origin")
        req.setValue("Manhwelia-iOS/1.0", forHTTPHeaderField: "User-Agent")
        if method != "GET", let csrfToken { req.setValue(csrfToken, forHTTPHeaderField: "X-CSRF-Token") }
        if let body { req.httpBody = try JSONSerialization.data(withJSONObject: body) }

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw ManhweliaError.server("Sunucudan geçerli yanıt alınamadı.") }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? decoder.decode(APIErrorEnvelope.self, from: data).error?.message)
                ?? (try? decoder.decode(ActionMessage.self, from: data).message)
                ?? "İstek başarısız oldu (\(http.statusCode))."
            throw ManhweliaError.server(message)
        }
        if T.self == EmptyResponse.self { return EmptyResponse() as! T }
        do { return try decoder.decode(T.self, from: data) }
        catch { throw ManhweliaError.server("Sunucu yanıtı uygulama biçimiyle uyuşmuyor.") }
    }
}

private struct CommentResponse: Decodable { let comments: [CommunityComment] }
