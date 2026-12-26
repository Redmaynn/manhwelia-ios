import SwiftUI

struct CommentsView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let targetType: String
    let targetId: String
    @Environment(\.dismiss) private var dismiss
    @State private var comments: [CommunityComment] = []
    @State private var text = ""
    @State private var spoiler = false
    @State private var replyParent: CommunityComment?
    @State private var revealedSpoilers: Set<String> = []
    @State private var busy = false
    @State private var error: String?
    @State private var sort = "newest"

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        Picker("Sıralama", selection: $sort) {
                            Text("Yeni").tag("newest"); Text("En beğenilen").tag("top"); Text("Eski").tag("oldest")
                        }.pickerStyle(.segmented).padding(.bottom, 4)
                        ForEach(comments) { comment in
                            VStack(alignment: .leading, spacing: 7) {
                                Text(comment.author.displayName ?? comment.author.username ?? "Okuyucu").font(.caption.bold()).foregroundStyle(MWTheme.purple)
                                if comment.isSpoiler == true && !revealedSpoilers.contains(comment.id) {
                                    Button("Spoiler yorumunu göster") { revealedSpoilers.insert(comment.id) }.font(.caption.bold()).tint(MWTheme.purple)
                                } else { Text(comment.body).font(.subheadline).foregroundStyle(.white) }
                                if let date = comment.createdAt { Text(date).font(.caption2).foregroundStyle(MWTheme.muted) }
                                HStack(spacing: 16) {
                                    Button { Task { await react(comment, value: "like") } } label: {
                                        Label("\(comment.likesCount ?? 0)", systemImage: comment.viewerReactions?.contains("like") == true ? "hand.thumbsup.fill" : "hand.thumbsup")
                                    }
                                    Button { Task { await react(comment, value: "dislike") } } label: {
                                        Label("\(comment.dislikesCount ?? 0)", systemImage: comment.viewerReactions?.contains("dislike") == true ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                                    }
                                    Button("🔥") { Task { await react(comment, value: "🔥") } }
                                    Button("💜") { Task { await react(comment, value: "💜") } }
                                    if api.user != nil { Button("Yanıtla") { replyParent = comment }.font(.caption.bold()) }
                                }.font(.caption).tint(MWTheme.purple)
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(13)
                                .background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 14))
                        }
                        if comments.isEmpty { Text("Henüz yorum yok.").foregroundStyle(MWTheme.muted).frame(maxWidth: .infinity).padding(25) }
                        if let error { Text(error).font(.footnote).foregroundStyle(.orange) }
                    }.padding(15)
                }
                if api.user != nil {
                    VStack(spacing: 9) {
                        if let replyParent {
                            HStack { Text("\(replyParent.author.displayName ?? "Okuyucu") kişisine yanıt").font(.caption).foregroundStyle(MWTheme.purple); Spacer(); Button { self.replyParent = nil } label: { Image(systemName: "xmark.circle.fill") }.tint(MWTheme.muted) }
                        }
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
            .task(id: sort) { await load() }
        }.preferredColorScheme(.dark)
    }

    private func load() async {
        do { comments = try await api.comments(targetType: targetType, targetId: targetId, sort: sort) }
        catch { self.error = error.localizedDescription }
    }

    private func send() async {
        busy = true; error = nil
        do {
            try await api.postComment(targetType: targetType, targetId: targetId, parentId: replyParent?.id, body: text, isSpoiler: spoiler)
            text = ""; spoiler = false; replyParent = nil; comments = try await api.comments(targetType: targetType, targetId: targetId, sort: sort)
        } catch { self.error = error.localizedDescription }
        busy = false
    }

    private func react(_ comment: CommunityComment, value: String) async {
        guard api.user != nil else { error = "Tepki vermek için giriş yap."; return }
        do { try await api.reactToComment(id: comment.id, reaction: value); comments = try await api.comments(targetType: targetType, targetId: targetId, sort: sort) }
        catch { self.error = error.localizedDescription }
    }
}
