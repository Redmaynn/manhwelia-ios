import SwiftUI

struct CoverView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let path: String?
    var width: CGFloat? = nil

    var body: some View {
        AsyncImage(url: api.url(path)) { phase in
            if case .success(let image) = phase {
                image.resizable().scaledToFill()
            } else if case .failure = phase {
                ZStack { MWTheme.surface; Image(systemName: "book.closed.fill").foregroundStyle(MWTheme.purple) }
            } else {
                ZStack { MWTheme.surface; ProgressView().tint(MWTheme.purple) }
            }
        }
        .frame(width: width, height: width.map { $0 * 1.45 } ?? 196)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
