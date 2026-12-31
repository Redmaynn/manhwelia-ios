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
    @State private var editing:CommunityComment?
    @State private var reporting:CommunityComment?
    @State private var deleting:CommunityComment?
    @State private var reportReason=""
    @State private var notice:String?
    @State private var revealedSpoilers: Set<String> = []
    @State private var busy = false
    @State private var error: String?
    @AppStorage("mw-comment-sort") private var sort = "newest"
    @AppStorage("mw-comment-preview-count") private var previewCount=5
    @State private var total=0
    @State private var page=1
    @State private var more=false
    @State private var open=true
    @State private var loading=false
    @State private var replies:[String:[CommunityComment]]=[:]
    @State private var replyPages:[String:Int]=[:]
    @State private var replyMore:Set<String>=[]

    var body: some View {
        Group {
            if inline { content } else { NavigationStack { content } }
        }.sheet(isPresented: $login) { NavigationStack { AccountView() }.environmentObject(api) }
        .alert("Yorumu bildir",isPresented:Binding(get:{reporting != nil},set:{if !$0{reporting=nil}}),presenting:reporting){row in
            TextField("Bildirme nedeni",text:$reportReason)
            Button("Gönder"){Task{await report(row)}}
            Button("Vazgeç",role:.cancel){}
        }
        .confirmationDialog("Yorum kaldırılsın mı?",isPresented:Binding(get:{deleting != nil},set:{if !$0{deleting=nil}}),titleVisibility:.visible,presenting:deleting){row in
            Button("Yorumu kaldır",role:.destructive){Task{await remove(row)}}
        }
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
                        Text("Yorumlar · \(total)").font(MWType.section)
                        HStack { ForEach(["newest","top","oldest"],id: \.self) { order in Button(order == "newest" ? "En yeni" : order == "top" ? "En beğenilen" : "En eski") { sort = order }.font(MWType.chapter).padding(8).background(sort == order ? MWTheme.deep : MWTheme.surface,in:Capsule()).buttonStyle(.plain) } }
                        ForEach(inline ? Array(comments.prefix(max(3,min(5,previewCount)))) : comments) { comment in
                            VStack(alignment: .leading, spacing: 7) {
                                HStack { let name=comment.author.displayName ?? comment.author.username ?? "Okuyucu"; avatar(comment); VStack(alignment:.leading,spacing:2){Text(name).font(MWType.card).foregroundStyle(MWTheme.purple);if let role=comment.author.role {Text(role).font(MWType.chapter).foregroundStyle(MWTheme.muted)}} }
                                if comment.pinned == true {Label("Sabitlenen yorum",systemImage:"pin.fill").font(MWType.chapter).foregroundStyle(MWTheme.lavender)}
                                if comment.isSpoiler == true && !revealedSpoilers.contains(comment.id) {
                                    Button("Spoiler yorumunu göster") { revealedSpoilers.insert(comment.id) }.font(MWType.chapter).tint(MWTheme.purple)
                                } else { Text(comment.isDeleted == true ? "Yorum kaldırıldı." : comment.body).font(MWType.body).foregroundStyle(.white) }
                                if let date = comment.createdAt { Text(relativeDate(date)).font(MWType.chapter).foregroundStyle(MWTheme.muted) }
                                HStack(spacing: 16) {
                                    Button { Task { await react(comment, value: comment.viewerReactions?.contains("like") == true ? "unlike" : "like") } } label: {
                                        Label("\(comment.likesCount ?? 0)", systemImage: comment.viewerReactions?.contains("like") == true ? "hand.thumbsup.fill" : "hand.thumbsup")
                                    }
                                    if api.user != nil && comment.isDeleted != true {
                                        Button("Yanıtla") { replyParent = comment;editing=nil }.font(MWType.chapter)
                                        Menu {
                                            if comment.canEdit==true {Button("Düzenle"){editing=comment;replyParent=nil;text=comment.body;spoiler=comment.isSpoiler==true}}
                                            if comment.canDelete==true {Button("Kaldır",role:.destructive){deleting=comment}}
                                            if comment.canEdit != true {Button("Bildir"){reportReason="";reporting=comment}}
                                        }label:{Image(systemName:"ellipsis").frame(minWidth:32,minHeight:32)}
                                    }
                                }.font(MWType.chapter).tint(MWTheme.purple)
                                if (comment.replies ?? 0)>0 {Button("Yanıtlar (\(comment.replies ?? 0))"){Task{await loadReplies(comment.id)}}.font(MWType.chapter)}
                                ForEach(replies[comment.id] ?? []) {reply in HStack(alignment:.top){avatar(reply);VStack(alignment:.leading){Text(reply.author.displayName ?? reply.author.username ?? "Okuyucu").font(MWType.chapter);Text(reply.isDeleted == true ? "Yorum kaldırıldı." : reply.isSpoiler == true ? "Spoiler içeren yanıt" : reply.body).font(MWType.secondary)}}.padding(.leading,16)}
                                if replyMore.contains(comment.id){Button("Daha fazla yanıt"){Task{await loadReplies(comment.id)}}.font(MWType.chapter)}
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(13)
                                .overlay(alignment:.bottom){Divider()}
                        }
                        if inline && total > previewCount { Button("Tüm \(total) yorumu görüntüle") { showAll=true } }
                        if !inline && more { Button("Daha fazla yorum") { Task{await load(append:true)} }.disabled(loading) }
                        if loading && comments.isEmpty {ProgressView()}
                        if comments.isEmpty && !loading && error == nil { Text("Henüz yorum yok.").foregroundStyle(MWTheme.muted).frame(maxWidth: .infinity).padding(25) }
                        if let error { Text(error).font(MWType.secondary).foregroundStyle(.orange);Button("Tekrar dene"){Task{await load()}} }
                        if let notice {Text(notice).font(MWType.chapter).foregroundStyle(MWTheme.mint)}
                    }.padding(15).sheet(isPresented:$showAll) { CommentsView(targetType:targetType,targetId:targetId).environmentObject(api) }
    }
    @ViewBuilder private var composer: some View {
                if !open {Text("Bu bölümde yorumlar kapalı.").font(MWType.chapter)} else if api.user != nil {
                    VStack(spacing: 9) {
                        if editing != nil {HStack{Text("Yorum düzenleniyor").font(MWType.chapter);Spacer();Button("Vazgeç"){editing=nil;text=""}}}
                        if let replyParent {
                            HStack { Text("\(replyParent.author.displayName ?? "Okuyucu") kişisine yanıt").font(MWType.chapter).foregroundStyle(MWTheme.purple); Spacer(); Button { self.replyParent = nil } label: { Image(systemName: "xmark.circle.fill") }.tint(MWTheme.muted) }
                        }
                        TextField("Yorumunu yaz…", text: $text, axis: .vertical).lineLimit(2...5)
                            .padding(12).background(MWTheme.surface, in: RoundedRectangle(cornerRadius: 13))
                        HStack {
                            Toggle("Spoiler", isOn: $spoiler).font(MWType.chapter).tint(MWTheme.purple)
                            Spacer()
                            Button(busy ? "Gönderiliyor…" : editing != nil ? "Kaydet" : "Gönder") { Task { await send() } }.buttonStyle(.borderedProminent).tint(MWTheme.purple).disabled(busy || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || text.count>1500)
                        }
                    }.padding(14).background(MWTheme.background)
                } else {
                    Button("Yorum yapmak için giriş yap") { login=true }.font(MWType.button).padding(14)
                }
            }
    private func avatar(_ comment:CommunityComment)->some View {
        ZStack {
            Circle().fill(MWTheme.raised)
            Text(String((comment.author.displayName ?? comment.author.username ?? "?").prefix(1)).uppercased()).font(MWType.card)
            if let url=api.url(comment.author.avatarUrl){RemoteArtwork(url:url).clipShape(Circle())}
        }.frame(width:32,height:32)
    }
    private func relativeDate(_ value:String)->String {
        let f=DateFormatter();f.locale=Locale(identifier:"en_US_POSIX");f.timeZone=TimeZone(secondsFromGMT:0);f.dateFormat="yyyy-MM-dd HH:mm:ss"
        guard let date=ISO8601DateFormatter().date(from:value) ?? f.date(from:value) else{return value}
        let relative=RelativeDateTimeFormatter();relative.locale=Locale(identifier:"tr_TR");relative.unitsStyle = .full
        return relative.localizedString(for:date,relativeTo:Date())
    }
    private func load(append:Bool=false) async {
        if append && loading{return}
        loading=true;error=nil
        let order=sort,requested=append ? page+1:1
        defer{loading=false}
        do {
            let result=try await api.commentPage(targetType:targetType,targetId:targetId,sort:order,page:requested)
            guard !Task.isCancelled,order==sort else{return}
            let rows=result.items.map(\.comment)
            if !append {comments=rows;replies=[:];replyPages=[:];replyMore=[]}
            else {let ids=Set(comments.map(\.id));comments += rows.filter{!ids.contains($0.id)}}
            total=result.total ?? comments.count;more=result.more ?? false;open=result.open ?? true;page=requested
        }catch {if !Task.isCancelled{self.error=error.localizedDescription}}
    }
    private func loadReplies(_ id:String) async {
        do {
            let next=(replyPages[id] ?? 0)+1
            let response=try await api.commentReplies(id:id,page:next)
            let existing=Set((replies[id] ?? []).map(\.id))
            replies[id,default:[]] += response.items.map(\.comment).filter{!existing.contains($0.id)}
            replyPages[id]=next
            if response.more==true{replyMore.insert(id)}else{replyMore.remove(id)}
        }catch{self.error=error.localizedDescription}
    }

    private func send() async {
        guard !busy else { return }
        busy = true; error = nil
        do {
            if let editing {try await api.editComment(id:editing.id,body:text,spoiler:spoiler)}
            else {try await api.postComment(targetType: targetType, targetId: targetId, parentId: replyParent?.id, body: text, isSpoiler: spoiler)}
            let parent=replyParent?.id
            text = ""; spoiler = false; replyParent = nil; editing=nil; await load();if let parent{await loadReplies(parent)}
        } catch { self.error = error.localizedDescription }
        busy = false
    }

    private func report(_ comment:CommunityComment) async {
        do {try await api.reportComment(id:comment.id,reason:reportReason);notice="Rapor ekibe gönderildi."}
        catch{self.error=error.localizedDescription}
    }
    private func remove(_ comment:CommunityComment) async {
        do {try await api.removeComment(id:comment.id);await load()}
        catch{self.error=error.localizedDescription}
    }
    private func react(_ comment: CommunityComment, value: String) async {
        guard api.user != nil else { error = "Tepki vermek için giriş yap."; return }
        do { try await api.reactToComment(id: comment.id, reaction: value); await load() }
        catch { self.error = error.localizedDescription }
    }
}
