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

    func logout() async {
        do { let _: EmptyResponse = try await request("/api/auth/logout", method: "POST", body: [:]) } catch { }
        HTTPCookieStorage.shared.cookies?.filter { $0.domain.contains("manhwelia.com") }.forEach {
            HTTPCookieStorage.shared.deleteCookie($0)
        }
        user = nil
        csrfToken = nil
    }

    func series(page: Int = 1, query: String = "") async throws -> SeriesPage {
        var parts = URLComponents(url: Self.origin.appending(path: "/api/series"), resolvingAgainstBaseURL: false)!
        parts.queryItems = [
            URLQueryItem(name: "sort", value: "updated"),
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "limit", value: "24"),
        ]
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !term.isEmpty { parts.queryItems?.append(URLQueryItem(name: "q", value: term)) }
        guard let url = parts.url else { throw ManhweliaError.invalidURL }
        return try await request(url)
    }

    func home() async throws -> HomePayload { try await request("/api/series/home") }

    func comments(targetType: String, targetId: String) async throws -> [CommunityComment] {
        var parts = URLComponents(url: Self.origin.appending(path: "/api/community/comments"), resolvingAgainstBaseURL: false)!
        parts.queryItems = [URLQueryItem(name: "targetType", value: targetType), URLQueryItem(name: "targetId", value: targetId)]
        guard let url = parts.url else { throw ManhweliaError.invalidURL }
        let result: CommentResponse = try await request(url)
        return result.comments
    }

    func postComment(targetType: String, targetId: String, body: String, isSpoiler: Bool) async throws {
        let _: EmptyResponse = try await request("/api/community/comments", method: "POST", body: [
            "targetType": targetType, "targetId": targetId, "body": body, "isSpoiler": isSpoiler,
        ])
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

    func setFavorite(seriesId: String, isFavorite: Bool) async throws {
        let _: EmptyResponse = try await request("/api/library/favorites", method: "POST", body: [
            "seriesId": seriesId, "status": "reading", "isFavorite": isFavorite,
        ])
    }

    func rate(seriesId: String, score: Int) async throws {
        let _: EmptyResponse = try await request("/api/series/\(seriesId)/rate", method: "POST", body: ["score": score])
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
