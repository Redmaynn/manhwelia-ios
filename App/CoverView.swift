import SwiftUI

typealias CoverView = SeriesCover

struct SeriesCover: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let path: String?
    var width: CGFloat? = nil

    var onColor:((Color)->Void)? = nil
    var body: some View {
        MWTheme.surface
            .aspectRatio(MWTheme.coverRatio, contentMode: .fit)
            .overlay { RemoteArtwork(url: api.url(path), trimCoverBars:true,focusY:0.24,onColor:onColor) }
            .frame(width: width)
            .clipShape(RoundedRectangle(cornerRadius: MWTheme.radius, style: .continuous))
    }
}
