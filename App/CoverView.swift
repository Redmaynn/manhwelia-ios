import SwiftUI

struct CoverView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let path: String?
    var width: CGFloat? = nil

    var body: some View {
        RemoteArtwork(url: api.url(path))
        .frame(width: width, height: width.map { $0 * 1.45 } ?? 196)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
