import Foundation

struct PagesSeries: Codable {
    let id: Int
    let title: String
    let description: String?
    let cover: String?
    let banner: String?
    let status: String?
    let views: Int?
    let lastTrNumber: Double?
    let lastTrDate: String?
    let genres: String?
    let seriesType: String?
    let spotlightRank: Int?
    let weeklyReads: Int?
    let scorePower: Double?
    let scoreStory: Double?
    let scoreArt: Double?
    let scoreCharacters: Double?
    let scoreWorld: Double?
    let scorePacing: Double?

    var editorRating: Double? {
        let criteria: [(Double?, Double)] = [(scorePower, 20), (scoreStory, 25), (scoreArt, 20), (scoreCharacters, 15), (scoreWorld, 10), (scorePacing, 10)]
        var points = 0.0
        var weight = 0.0
        for (value, factor) in criteria {
            guard let value, value.isFinite, (0...10).contains(value) else { continue }
            points += value * factor
            weight += factor
        }
        return weight > 0 ? points / weight : nil
    }

    var card: SeriesCard {
        SeriesCard(id: String(id), slug: String(id), title: title, description: description,
                   type: seriesType, status: status, coverUrl: Self.image(cover), bannerUrl: Self.image(banner, folder: "banners"),
                   ratingAvg: editorRating, ratingCount: nil, totalChapters: nil, genres: genreValues)
    }

    private var genreValues: [Genre] {
        (genres ?? "").split(separator: ",").map {
            let name = $0.trimmingCharacters(in: .whitespacesAndNewlines)
            return Genre(id: name, slug: name, nameEn: nil, nameTr: name, color: nil)
        }.filter { !$0.id.isEmpty }
    }

    static func image(_ path: String?, folder: String = "covers") -> String? {
        guard let path, !path.isEmpty else { return nil }
        if path.hasPrefix("https://") || path.hasPrefix("/") { return path }
        if path.hasPrefix("uploads/") { return "/" + path }
        if path.hasPrefix("covers/") || path.hasPrefix("banners/") { return "/uploads/" + path }
        return "/uploads/" + folder + "/" + (path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "")
    }
}

private struct ChapterTimestamp: Decodable {
    let display: String?
    init(from decoder: Decoder) throws {
        let single = try decoder.singleValueContainer()
        if let value = try? single.decode(Double.self), value > 0, value < 100_000_000_000_000 {
            let date = Date(timeIntervalSince1970: value > 10_000_000_000 ? value/1000 : value)
            display = date.formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier:"tr_TR")))
        } else if let value = try? single.decode(String.self),
                  let date = ISO8601DateFormatter().date(from:String(value.prefix(10)) + "T12:00:00Z") {
            display = date.formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier:"tr_TR")))
        } else { display = nil }
    }
}

struct PagesChapter: Decodable {
    private let createdAt: ChapterTimestamp?
    let id: Int
    let chapterNumber: Double
    let title: String?
    func chapter(seriesID: String) -> Chapter {
        Chapter(id: String(id), seriesId: seriesID, chapterNumber: chapterNumber,
                title: title ?? "", slug: String(id), pageCount: 0, publishState: "published", addedDate: createdAt?.display)
    }
    var reference: ChapterReference {
        ChapterReference(id: String(id), chapterNumber: chapterNumber, title: title ?? "", slug: String(id))
    }
}

struct PagesReader: Decodable {
    let pages: [Page]
    let chapter: Info
    let chapters: [PagesChapter]
    let previous: PagesChapter?
    let next: PagesChapter?
    struct Page: Decodable {
        let id: Int
        let number: Int
        let url: String
    }
    struct Info: Decodable {
        let id: Int
        let seriesId: Int
        let chapterNumber: Double
        let title: String?
        let seriesTitle: String
        let seriesCover: String?
    }
}

struct PagesComments: Decodable {
    let items: [Item]
    let total: Int?
    let more: Bool?
    let open: Bool?
    struct Item: Decodable {
        let id: Int
        let parentId: Int?
        let content: String
        let deleted: Bool
        let spoiler: Bool
        let createdAt: String?
        let likes: Int
        let liked: Bool
        let replies: Int?
        let pinned:Bool?
        let canEdit:Bool?
        let canDelete:Bool?
        let author: Author?
        var comment: CommunityComment {
            CommunityComment(id: String(id), body: content, isSpoiler: spoiler, isDeleted: deleted,
                parentId: parentId.map { String($0) }, likesCount: likes, dislikesCount: nil,
                viewerReactions: liked ? ["like"] : [], createdAt: createdAt,
                author: CommentAuthor(role:author?.role,username: author?.username, displayName: author?.displayName, avatarUrl: author?.avatar),replies:replies,pinned:pinned,canEdit:canEdit,canDelete:canDelete)
        }
    }
    struct Author: Decodable {
        let role:String?
        let username: String?
        let displayName: String?
        let avatar: String?
    }
}
