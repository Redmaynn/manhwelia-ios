struct MobileLibrary: Decodable {
    let favorites:[Int]
    let history:[MobileHistoryRow]
}
struct MobileHistoryRow: Decodable {
    let chapterId:Int
    let seriesId:Int
    let chapterNumber:Double
    let chapterTitle:String?
    let seriesTitle:String
    let cover:String?
    let pageCount:Int
    var item:ReadingHistoryItem { ReadingHistoryItem(id:String(chapterId),seriesId:String(seriesId),seriesSlug:String(seriesId),seriesTitle:seriesTitle,coverUrl:PagesSeries.image(cover),chapterId:String(chapterId),chapterNumber:chapterNumber,chapterSlug:String(chapterId),chapterTitle:chapterTitle ?? "") }
}
