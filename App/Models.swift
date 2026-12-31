import Foundation

struct SeriesCard: Decodable, Identifiable, Hashable {
    let id: String
    let slug: String
    let title: String
    let description: String?
    let type: String?
    let status: String?
    let coverUrl: String?
    let bannerUrl: String?
    let ratingAvg: Double?
    let ratingCount: Int?
    let totalChapters: Int?
    let genres: [Genre]?

    var displayRating: String { ratingAvg.map { String(format: "%.1f", $0) } ?? "—" }
}

struct Genre: Decodable, Hashable {
    let id: String
    let slug: String
    let nameEn: String?
    let nameTr: String?
    let color: String?
}

struct SeriesPage: Decodable {
    let items: [SeriesCard]
    let total: Int
    let page: Int
    let totalPages: Int
}

struct HomePayload: Decodable {
    let featured: [SeriesCard]?
    let trending: [SeriesCard]?
    let popular: [SeriesCard]?
    let latest: [SeriesCard]?
    let newSeries: [SeriesCard]?
    let editorsPicks: [SeriesCard]?
    let announcements: [Announcement]?
}

struct Announcement: Decodable, Identifiable {
    let id: String
    let title: String
    let content: String
    let type: String?
    let linkUrl: String?
}

struct CommunityComment: Decodable, Identifiable {
    let id: String
    let body: String
    let isSpoiler: Bool?
    let isDeleted: Bool?
    let parentId: String?
    let likesCount: Int?
    let dislikesCount: Int?
    let viewerReactions: [String]?
    let createdAt: String?
    let author: CommentAuthor
    var replies: Int? = nil
    var pinned:Bool? = nil
    var canEdit:Bool? = nil
    var canDelete:Bool? = nil
}

struct CommentAuthor: Decodable {
    var role: String? = nil
    let username: String?
    let displayName: String?
    let avatarUrl: String?
}

struct Chapter: Decodable, Identifiable, Hashable {
    let id: String
    let seriesId: String
    let chapterNumber: Double
    let title: String
    let slug: String
    let pageCount: Int
    let publishState: String?
    var addedDate: String? = nil

    var label: String {
        let number = chapterNumber.formatted(.number.precision(.fractionLength(0...2)))
        return title.isEmpty ? "Bölüm \(number)" : "Bölüm \(number) · \(title)"
    }
}

struct SeriesDetail: Decodable {
    let series: SeriesCard
    let chapters: [Chapter]
    let userState: SeriesUserState?
}

struct SeriesUserState: Decodable {
    let favorite: FavoriteState?
    let userRating: Double?
}

struct FavoriteState: Decodable {
    let isFavorite: Bool
}

struct ChapterImage: Decodable, Identifiable {
    let id: String
    let pageOrder: Int
    let url: String
    let width: Int?
    let height: Int?
}

struct ReaderPayload: Decodable {
    let series: SeriesCard
    let chapter: ReaderChapter
    let images: [ChapterImage]
    let savedProgress: SavedProgress?
    let prevChapter: ChapterReference?
    let nextChapter: ChapterReference?
    let allChapters: [ChapterReference]?
}

struct ChapterReference: Decodable, Identifiable {
    let id: String
    let chapterNumber: Double
    let title: String
    let slug: String
}

struct SavedProgress: Decodable {
    let lastPage: Int
    let scrollPercent: Int?
    let isCompleted: Bool?
}

struct ReaderChapter: Decodable {
    let id: String
    let seriesId: String
    let chapterNumber: Double
    let title: String
    let slug: String
    let pageCount: Int
}

struct AuthUser: Decodable, Identifiable {
    let id: String
    let username: String?
    let email: String?
    let displayName: String?
    let avatarUrl: String?
    let bannerUrl: String?
    let role: String?
    let bio: String?
    let themeColor: String?
    let readerSettings: ReaderPreferences?

    private enum CodingKeys: String, CodingKey {
        case id, username, email, displayName, avatarUrl, bannerUrl, avatar, banner, role, bio, themeColor, readerSettings
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let number = try? c.decode(Int.self, forKey: .id) { id = String(number) }
        else { id = try c.decode(String.self, forKey: .id) }
        username = try c.decodeIfPresent(String.self, forKey: .username)
        email = try c.decodeIfPresent(String.self, forKey: .email)
        displayName = try c.decodeIfPresent(String.self, forKey: .displayName)
        avatarUrl = try c.decodeIfPresent(String.self, forKey: .avatarUrl) ?? c.decodeIfPresent(String.self, forKey: .avatar)
        bannerUrl = try c.decodeIfPresent(String.self, forKey: .bannerUrl) ?? c.decodeIfPresent(String.self, forKey: .banner)
        role = try c.decodeIfPresent(String.self, forKey: .role)
        bio = try c.decodeIfPresent(String.self, forKey: .bio)
        themeColor = try c.decodeIfPresent(String.self, forKey: .themeColor)
        readerSettings = try c.decodeIfPresent(ReaderPreferences.self, forKey: .readerSettings)
    }
}

struct ProfileEnvelope: Decodable {
    let profile: EditableProfile
}

struct EditableProfile: Decodable {
    let displayName: String?
    let bio: String?
    let themeColor: String?
}

struct ReaderPreferences: Codable {
    let mode: String
    let direction: String
    let imageWidth: Int
    let zoom: Int
    let brightness: Int
    let gap: Int
    let bgColor: String
    let autoScroll: Bool
    let autoScrollSpeed: Int
    let preloadCount: Int
}

struct AuthResponse: Decodable {
    let user: AuthUser?
    let csrfToken: String?
    let authCapabilities: AuthCapabilities?
}

struct AuthCapabilities: Decodable {
    let turnstileEnabled: Bool?
    let turnstileSiteKey: String?
}

struct LoginResponse: Decodable {
    let user: AuthUser?
    let csrfToken: String?
    let requiresTwoFactor: Bool?
}

struct ActionMessage: Decodable {
    let ok: Bool?
    let message: String?
    let emailConfigured: Bool?
}

struct NotificationItem: Decodable, Identifiable {
    let id: String
    let type: String?
    let title: String?
    let body: String?
    let linkUrl: String?
    let isRead: Int?
    let createdAt: String?
}

struct NotificationsPayload: Decodable {
    let items: [NotificationItem]
    let unreadCount: Int
}

struct SupportTicketResult: Decodable { let id: String }

struct APIErrorEnvelope: Decodable {
    struct Detail: Decodable { let message: String? }
    let error: Detail?
}

struct EmptyResponse: Decodable {}

struct LibraryPayload: Decodable {
    let favorites: [LibraryFavorite]
    let lists: [ReadingList]?
    let history: [ReadingHistoryItem]
}

struct LibraryFavorite: Decodable, Identifiable {
    let id: String
    let seriesId: String
    let status: String
    let isFavorite: Int
    let slug: String
    let title: String
    let coverUrl: String?
    let totalChapters: Int?
    let ratingAvg: Double?
}

struct ReadingList: Decodable, Identifiable {
    let id: String
    let name: String?
    let itemsCount: Int?
    let description: String?
    let isPublic: Int?
}

struct ReadingListDetail: Decodable {
    let list: ReadingList
    let items: [SeriesCard]
}

struct ReadingHistoryItem: Codable, Identifiable {
    let id: String
    let seriesId: String
    let seriesSlug: String
    let seriesTitle: String
    let coverUrl: String?
    let chapterId: String
    let chapterNumber: Double
    let chapterSlug: String
    let chapterTitle: String
}
