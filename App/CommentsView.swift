import SwiftUI

struct CommentsView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let targetType: String
    let targetId: String
    @Environment(\.dismiss) private var dismiss
    @State private var comments: [CommunityComment] = []
    @State private var text = ""
    @State private var spoiler = false
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(comments) { comment in
                            VStack(alignment: .leading, spacing: 7) {
                                Text(comment.author.displayName ?? comment.author.username ?? "Okuyucu").font(.caption.bold()).foregroundStyle(MWTheme.purple)
                                Text(comment.body).font(.subheadline).foregroundStyle(.white)
                                if let date = comment.createdAt { Text(date).font(.caption2).foregroundStyle(MWTheme.muted) }
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(13)
                                .background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 14))
                        }
                        if comments.isEmpty { Text("Henüz yorum yok.").foregroundStyle(MWTheme.muted).frame(maxWidth: .infinity).padding(25) }
                        if let error { Text(error).font(.footnote).foregroundStyle(.orange) }
                    }.padding(15)
                }
                if api.user != nil {
                    VStack(spacing: 9) {
                        TextField("Yorumunu yaz…", text: $text, axis: .vertical).lineLimit(2...5)
                            .padding(12).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 13))
                        HStack {
                            Toggle("Spoiler", isOn: $spoiler).font(.caption).tint(MWTheme.purple)
                            Spacer()
                            Button("Gönder") { Task { await send() } }.buttonStyle(.borderedProminent).tint(MWTheme.purple).disabled(busy || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }.padding(14).background(MWTheme.background)
                } else {
                    Text("Yorum yazmak için Hesap sekmesinden giriş yap.").font(.caption).foregroundStyle(MWTheme.muted).padding(14)
                }
            }
            .background(MWTheme.background)
            .navigationTitle("Yorumlar").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Kapat") { dismiss() }.tint(MWTheme.purple) } }
            .task { await load() }
        }.preferredColorScheme(.dark)
    }

    private func load() async {
        do { comments = try await api.comments(targetType: targetType, targetId: targetId) }
        catch { self.error = error.localizedDescription }
    }

    private func send() async {
        busy = true; error = nil
        do {
            try await api.postComment(targetType: targetType, targetId: targetId, body: text, isSpoiler: spoiler)
            text = ""; spoiler = false; comments = try await api.comments(targetType: targetType, targetId: targetId)
        } catch { self.error = error.localizedDescription }
        busy = false
    }
}
