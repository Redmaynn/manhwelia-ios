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

    private let session: URLSession
    private let decoder = JSONDecoder()

    private init() {
        let config = URLSessionConfiguration.default
        config.httpCookieStorage = HTTPCookieStorage.shared
        config.httpShouldSetCookies = true
        config.httpCookieAcceptPolicy = .always
        config.waitsForConnectivity = true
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
        } catch {
            user = nil
            csrfToken = nil
            authCapabilities = nil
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
        if user == nil { await loadSession() }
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

    func forgotPassword(email: String, turnstileToken: String?) async throws -> ActionMessage {
        var body: [String: Any] = ["email": email]
        if let turnstileToken, !turnstileToken.isEmpty { body["turnstileToken"] = turnstileToken }
        return try await request("/api/auth/forgot-password", method: "POST", body: body)
    }

    func resetPassword(token: String, password: String) async throws {
        let _: EmptyResponse = try await request("/api/auth/reset-password", method: "POST", body: ["token": token, "password": password])
    }

    func logout() async {
        do { let _: EmptyResponse = try await request("/api/auth/logout", method: "POST", body: [:]) } catch { }
        HTTPCookieStorage.shared.cookies?.filter { $0.domain.contains("manhwelia.com") }.forEach {
            HTTPCookieStorage.shared.deleteCookie($0)
        }
        user = nil
        csrfToken = nil
    }

    func series(page: Int = 1, query: String = "", sort: String = "updated") async throws -> SeriesPage {
        var parts = URLComponents(url: Self.origin.appending(path: "/api/series"), resolvingAgainstBaseURL: false)!
        parts.queryItems = [
            URLQueryItem(name: "sort", value: sort),
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "limit", value: "24"),
        ]
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !term.isEmpty { parts.queryItems?.append(URLQueryItem(name: "q", value: term)) }
        guard let url = parts.url else { throw ManhweliaError.invalidURL }
        return try await request(url)
    }

    func home() async throws -> HomePayload {
        do { return try await request("/api/home") }
        catch { return try await request("/api/series/home") }
    }

    func comments(targetType: String, targetId: String, sort: String = "newest") async throws -> [CommunityComment] {
        var parts = URLComponents(url: Self.origin.appending(path: "/api/community/comments"), resolvingAgainstBaseURL: false)!
        parts.queryItems = [URLQueryItem(name: "targetType", value: targetType), URLQueryItem(name: "targetId", value: targetId), URLQueryItem(name: "sort", value: sort)]
        guard let url = parts.url else { throw ManhweliaError.invalidURL }
        let result: CommentResponse = try await request(url)
        return result.comments
    }

    func reactToComment(id: String, reaction: String) async throws {
        let _: EmptyResponse = try await request("/api/community/comments/\(id)/react", method: "POST", body: ["reaction": reaction])
    }

    func updateProfile(displayName: String, bio: String, themeColor: String) async throws {
        let _: EmptyResponse = try await request("/api/users/me/profile", method: "PATCH", body: [
            "displayName": displayName, "bio": bio, "themeColor": themeColor,
        ])
        await loadSession()
    }

    func editableProfile(username: String) async throws -> EditableProfile {
        let encoded = username.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? username
        let response: ProfileEnvelope = try await request("/api/users/\(encoded)")
        return response.profile
    }

    func notifications() async throws -> NotificationsPayload { try await request("/api/users/notifications") }

    func markNotificationRead(id: String) async throws {
        let _: EmptyResponse = try await request("/api/users/notifications/\(id)/read", method: "POST", body: [:])
    }

    func markAllNotificationsRead() async throws {
        let _: EmptyResponse = try await request("/api/users/notifications/read-all", method: "POST", body: [:])
    }

    func submitSupport(email: String, category: String, subject: String, message: String, turnstileToken: String?) async throws {
        var body: [String: Any] = ["email": email, "category": category, "subject": subject, "message": message]
        if let turnstileToken, !turnstileToken.isEmpty { body["turnstileToken"] = turnstileToken }
        let _: SupportTicketResult = try await request("/api/support/tickets", method: "POST", body: body)
    }

    func postComment(targetType: String, targetId: String, parentId: String?, body: String, isSpoiler: Bool) async throws {
        var payload: [String: Any] = ["targetType": targetType, "targetId": targetId, "body": body, "isSpoiler": isSpoiler]
        if let parentId { payload["parentId"] = parentId }
        let _: EmptyResponse = try await request("/api/community/comments", method: "POST", body: payload)
    }

    func detail(slug: String) async throws -> SeriesDetail {
        try await request("/api/series/\(slug.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? slug)")
    }

    func reader(seriesSlug: String, chapterSlug: String) async throws -> ReaderPayload {
        let series = seriesSlug.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? seriesSlug
        let chapter = chapterSlug.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? chapterSlug
        return try await request("/api/series/\(series)/chapters/\(chapter)")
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
        guard user != nil else { return }
        do {
            let _: EmptyResponse = try await request("/api/library/progress", method: "POST", body: [
                "seriesId": seriesId, "chapterId": chapterId, "lastPage": page,
                "scrollPercent": pageCount > 0 ? min(100, Int(Double(page) / Double(pageCount) * 100)) : 0,
                "isCompleted": page >= pageCount,
            ])
        } catch { }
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
                ?? "İstek başarısız oldu (\(http.statusCode))."
            throw ManhweliaError.server(message)
        }
        if T.self == EmptyResponse.self { return EmptyResponse() as! T }
        do { return try decoder.decode(T.self, from: data) }
        catch { throw ManhweliaError.server("Sunucu yanıtı uygulama biçimiyle uyuşmuyor.") }
    }
}

private struct CommentResponse: Decodable { let comments: [CommunityComment] }
