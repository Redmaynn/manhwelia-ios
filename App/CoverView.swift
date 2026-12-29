import SwiftUI

struct CoverView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let path: String?
    var width: CGFloat? = nil

    var body: some View {
        MWTheme.surface
            .aspectRatio(MWTheme.coverRatio, contentMode: .fit)
            .overlay { RemoteArtwork(url: api.url(path), trimCoverBars: true) }
            .frame(width: width)
            .clipShape(RoundedRectangle(cornerRadius: MWTheme.radius, style: .continuous))
    }
}
