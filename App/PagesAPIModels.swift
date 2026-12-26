import Foundation

struct PagesSeries: Decodable {
    let id: Int
    let title: String
    let description: String?
    let cover: String?
    let banner: String?
    let status: String?
    let views: Int?
    let lastTrDate: String?

    var card: SeriesCard {
        SeriesCard(id: String(id), slug: String(id), title: title, description: description,
                   type: nil, status: status, coverUrl: Self.image(cover), bannerUrl: Self.image(banner),
                   ratingAvg: nil, ratingCount: nil, totalChapters: nil, genres: nil)
    }

    static func image(_ path: String?) -> String? {
        guard let path, !path.isEmpty else { return nil }
        if path.hasPrefix("https://") || path.hasPrefix("/") { return path }
        if path.hasPrefix("uploads/") { return "/" + path }
        return "/uploads/covers/" + path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)!
    }
}

struct PagesChapter: Decodable {
    let id: Int
    let chapterNumber: Double
    let title: String?
    func chapter(seriesID: String) -> Chapter {
        Chapter(id: String(id), seriesId: seriesID, chapterNumber: chapterNumber,
                title: title ?? "", slug: String(id), pageCount: 0, publishState: "published")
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
