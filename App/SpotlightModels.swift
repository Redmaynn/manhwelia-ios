import Foundation
import SwiftUI

struct SpotlightSettings: Codable, Equatable {
    var enabled = true
    var interval = 6
    var maxActive = 5
}
struct SpotlightConfiguration: Codable {
    var configured: Bool
    var revision: Int
    var settings: SpotlightSettings
    var items: [SpotlightBanner]
}
struct SpotlightBanner: Codable, Identifiable, Equatable {
    var id = UUID().uuidString.lowercased()
    var seriesId: Int
    var title = ""
    var description = ""
    var image = ""
    var logo = ""
    var tag = ""
    var platform = "mobile"
    var state: String? = "draft"
    var startAt: Int? = nil
    var endAt: Int? = nil
    var aspect = "16:9"
    var focusX = 0.5
    var focusY = 0.5
    var zoom = 1.0
    var titlePosition = "leading"
    var titleSize = 30.0
    var titleColor = "#ffffff"
    var showDescription = true
    var showRating = true
    var showGenres = true
    var showChapter = true
    var shade = 0.72
    var gradient = "bottom"
    var buttonPosition = "leading"
    var buttonText = "Hemen Oku"
    var accent = "#9563e8"
    var showFavorite = true
    var showDetails = true

    static func fallback(_ item: SeriesCard, editor: Bool) -> Self {
        var banner = Self(seriesId: Int(item.id) ?? 0)
        banner.id = "series-" + item.id
        banner.tag = editor ? "Editörün seçimi" : "Öne çıkan"
        return banner
    }
}
struct SpotlightMutation: Encodable {
    var revision: Int
    var action: String
    var item: SpotlightBanner? = nil
    var id: String? = nil
    var ids: [String]? = nil
    var settings: SpotlightSettings? = nil
}
struct SpotlightUpload: Decodable { let url: String }
struct SpotlightCapability: Decodable { let allowed: Bool }

extension Color {
    static func spotlightHex(_ value: String, fallback: Color = .white) -> Color {
        guard value.count == 7, value.first == "#", let n = UInt32(value.dropFirst(), radix: 16) else { return fallback }
        return Color(red: Double((n >> 16) & 255) / 255, green: Double((n >> 8) & 255) / 255, blue: Double(n & 255) / 255)
    }
}
