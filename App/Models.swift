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

    var displayRating: String { String(format: "%.1f", ratingAvg ?? 0) }
}

struct Genre: Decodable, Hashable {
    let id: String
    let slug: String
    let name: String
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
}

struct CommunityComment: Decodable, Identifiable {
    let id: String
    let body: String
    let isSpoiler: Bool?
    let createdAt: String?
    let author: CommentAuthor
}

struct CommentAuthor: Decodable {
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
    let displayName: String?
    let avatarUrl: String?
    let role: String?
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
}

struct ReadingHistoryItem: Decodable, Identifiable {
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
