import SwiftUI

struct CoverView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let path: String?
    var width: CGFloat? = nil

    var body: some View {
        MWTheme.surface
            .aspectRatio(2.0 / 3.0, contentMode: .fit)
            .overlay { RemoteArtwork(url: api.url(path), trimCoverBars: true) }
            .frame(width: width)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
