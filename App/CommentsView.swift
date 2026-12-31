import SwiftUI

struct CommentsView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    let targetType: String
    let targetId: String
    var inline = false
    @State private var showAll = false
    @State private var login = false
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
        Group {
            if inline { content } else { NavigationStack { content } }
        }.sheet(isPresented: $login) { NavigationStack { AccountView() }.environmentObject(api) }
        .onChange(of: api.user?.id) { id in if id != nil { login = false; Task { await load() } } }
    }
    private var content: some View {
            VStack(spacing: 0) {
                Group {
                    if inline { commentRows } else { ScrollView { commentRows } }
                }
                composer
            }
            .background(MWTheme.background)
            .navigationTitle("Yorumlar").navigationBarTitleDisplayMode(.inline)
            .toolbar { if !inline { ToolbarItem(placement: .topBarTrailing) { Button("Kapat") { dismiss() }.tint(MWTheme.purple) } } }
            .task(id: sort) { await load() }
    }
    private var commentRows: some View {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        Text("Yorumlar · \(comments.count)").font(MWType.section)
                        HStack { ForEach(["newest","top","oldest"],id: \.self) { order in Button(order == "newest" ? "En yeni" : order == "top" ? "En beğenilen" : "En eski") { sort = order }.font(MWType.chapter).padding(8).background(sort == order ? MWTheme.deep : MWTheme.surface,in:Capsule()).buttonStyle(.plain) } }
                        ForEach(inline ? Array(comments.prefix(5)) : comments) { comment in
                            VStack(alignment: .leading, spacing: 7) {
                                HStack { let name=comment.author.displayName ?? comment.author.username ?? "Okuyucu"; Text(String(name.prefix(1)).uppercased()).font(MWType.card).frame(width:32,height:32).background(MWTheme.raised,in:Circle()); Text(name).font(MWType.card).foregroundStyle(MWTheme.purple) }
                                if comment.isSpoiler == true && !revealedSpoilers.contains(comment.id) {
                                    Button("Spoiler yorumunu göster") { revealedSpoilers.insert(comment.id) }.font(MWType.chapter).tint(MWTheme.purple)
                                } else { Text(comment.body).font(MWType.body).foregroundStyle(.white) }
                                if let date = comment.createdAt { Text(date).font(MWType.chapter).foregroundStyle(MWTheme.muted) }
                                HStack(spacing: 16) {
                                    Button { Task { await react(comment, value: comment.viewerReactions?.contains("like") == true ? "unlike" : "like") } } label: {
                                        Label("\(comment.likesCount ?? 0)", systemImage: comment.viewerReactions?.contains("like") == true ? "hand.thumbsup.fill" : "hand.thumbsup")
                                    }
                                    if api.user != nil { Button("Yanıtla") { replyParent = comment }.font(MWType.chapter) }
                                }.font(MWType.chapter).tint(MWTheme.purple)
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(13)
                                .overlay(alignment:.bottom){Divider()}
                        }
                        if inline && comments.count > 5 { Button("Tüm yorumları görüntüle") { showAll=true } }
                        if comments.isEmpty { Text("Henüz yorum yok.").foregroundStyle(MWTheme.muted).frame(maxWidth: .infinity).padding(25) }
                        if let error { Text(error).font(MWType.secondary).foregroundStyle(.orange) }
                    }.padding(15).sheet(isPresented:$showAll) { CommentsView(targetType:targetType,targetId:targetId).environmentObject(api) }
    }
    @ViewBuilder private var composer: some View {
                if api.user != nil {
                    VStack(spacing: 9) {
                        if let replyParent {
                            HStack { Text("\(replyParent.author.displayName ?? "Okuyucu") kişisine yanıt").font(MWType.chapter).foregroundStyle(MWTheme.purple); Spacer(); Button { self.replyParent = nil } label: { Image(systemName: "xmark.circle.fill") }.tint(MWTheme.muted) }
                        }
                        TextField("Yorumunu yaz…", text: $text, axis: .vertical).lineLimit(2...5)
                            .padding(12).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 13))
                        HStack {
                            Toggle("Spoiler", isOn: $spoiler).font(MWType.chapter).tint(MWTheme.purple)
                            Spacer()
                            Button("Gönder") { Task { await send() } }.buttonStyle(.borderedProminent).tint(MWTheme.purple).disabled(busy || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }.padding(14).background(MWTheme.background)
                } else {
                    Button("Yorum yapmak için giriş yap") { login=true }.font(MWType.button).padding(14)
                }
            }
    private func load() async {
        do { comments = try await api.comments(targetType: targetType, targetId: targetId, sort: sort) }
        catch { self.error = error.localizedDescription }
    }

    private func send() async {
        guard !busy else { return }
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
