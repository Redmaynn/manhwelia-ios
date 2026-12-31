import SwiftUI

struct StudioCommentPage: Decodable {
    let items:[StudioComment]
    let total:Int
    let pages:Int
    let canDelete:Bool
    let canResolve:Bool
}
struct StudioComment: Decodable,Identifiable {
    let id:Int
    let username:String
    let displayName:String?
    let seriesId:Int
    let chapterId:Int?
    let seriesTitle:String
    let chapterNumber:Double?
    let content:String
    let createdAt:String?
    let readerDeletedAt:String?
    let readerHiddenBy:Int?
    let readerParentId:Int?
    let pinned:Int?
    let likes:Int
    let reports:Int
}
struct StudioReportPage:Decodable {let items:[StudioReport]}
struct StudioReport:Decodable,Identifiable {
    let id:Int
    let reason:String
    let status:String
    let username:String?
}
struct StudioComments:View {
    @EnvironmentObject private var api:ManhweliaAPI
    @State private var result:StudioCommentPage?
    @State private var query=""
    @State private var scope=""
    @State private var status=""
    @State private var page=1
    @State private var loading=false
    @State private var message:String?
    @State private var selected:StudioComment?
    @State private var confirmation:StudioComment?
    @State private var removal:StudioComment?
    @State private var seriesFilter=""
    @State private var chapterFilter=""
    var body:some View {
        ScrollView {
            if api.canManageSpotlight {
                LazyVStack(alignment:.leading,spacing:16) {
                    ShelfHeading("Yorum yönetimi")
                    HStack {
                        Image(systemName:"magnifyingglass")
                        TextField("Seri, kullanıcı veya yorum ara",text:$query).submitLabel(.search)
                            .onSubmit{page=1;Task{await load()}}
                        Button("Ara"){page=1;Task{await load()}}
                    }.padding(12).background(MWTheme.surface,in:RoundedRectangle(cornerRadius:12))
                    HStack {
                        Picker("İçerik",selection:$scope){Text("Tümü").tag("");Text("Seriler").tag("series");Text("Bölümler").tag("chapter")}
                        Picker("Durum",selection:$status){Text("Tümü").tag("");Text("Yayında").tag("visible");Text("Gizli").tag("hidden");Text("Bildirilen").tag("reported");Text("Kaldırılmış").tag("removed")}
                    }.tint(MWTheme.purple)
                    HStack {
                        if !seriesFilter.isEmpty || !chapterFilter.isEmpty {Button("Seri / bölüm filtresini temizle"){seriesFilter="";chapterFilter="";page=1;Task{await load()}}}
                        Spacer();NavigationLink("İşlem geçmişi"){StudioModerationHistory()}
                    }.font(MWType.chapter)
                    if let message {Text(message).font(MWType.secondary).foregroundStyle(MWTheme.danger)}
                    if loading {ProgressView()}
                    if let result {
                        Text("\(result.total) yorum").font(MWType.chapter).foregroundStyle(MWTheme.muted)
                        ForEach(result.items){row in
                            VStack(alignment:.leading,spacing:8){
                                HStack {
                                    Text(row.displayName ?? row.username).font(MWType.card)
                                    Spacer()
                                    Text(row.readerDeletedAt == nil ? "Yayında" : "Gizli").font(MWType.chapter).foregroundStyle(MWTheme.purple)
                                }
                                Text(row.seriesTitle+(row.chapterNumber.map{" · Bölüm "+$0.formatted()} ?? " · Seri")).font(MWType.chapter).foregroundStyle(MWTheme.muted)
                                Text(row.content.isEmpty ? "Kaldırılmış yorum" : row.content).font(MWType.body)
                                HStack {
                                    Label(String(row.likes),systemImage:"hand.thumbsup")
                                    Button{selected=row}label:{Label(String(row.reports)+" rapor",systemImage:"flag")}
                                    Spacer()
                                    if result.canDelete && (row.readerDeletedAt==nil || row.readerHiddenBy != nil) {
                                        Button(row.readerDeletedAt==nil ? "Gizle":"Geri yükle"){confirmation=row}
                                    }
                                }.font(MWType.chapter).foregroundStyle(MWTheme.purple)
                                Menu {
                                    if result.canDelete && row.readerDeletedAt==nil && row.readerParentId==nil {Button(row.pinned==1 ? "Sabitlemeyi kaldır":"Yorumu sabitle"){Task{await pin(row)}}}
                                    Button("Bu seriyi filtrele"){seriesFilter=String(row.seriesId);chapterFilter="";page=1;Task{await load()}}
                                    if let chapter=row.chapterId{Button("Bu bölümü filtrele"){chapterFilter=String(chapter);seriesFilter=String(row.seriesId);page=1;Task{await load()}}}
                                    if result.canDelete && (row.readerDeletedAt == nil || row.readerHiddenBy != nil) {Button("Kalıcı olarak kaldır",role:.destructive){removal=row}}
                                }label:{Label("İşlemler",systemImage:"ellipsis.circle").font(MWType.chapter)}
                                Divider()
                            }.padding(.vertical,6)
                        }
                        HStack {
                            Button("Önceki"){page-=1;Task{await load()}}.disabled(page<=1 || loading)
                            Spacer();Text("\(page) / \(result.pages)").font(MWType.chapter);Spacer()
                            Button("Sonraki"){page+=1;Task{await load()}}.disabled(page>=result.pages || loading)
                        }
                    }
                }.padding(16)
            }else{Text("Founder erişimi gerekli.").padding()}
        }.background(MWTheme.background).navigationTitle("Yorum merkezi").navigationBarTitleDisplayMode(.inline)
            .task {await load()}
            .onChange(of:scope){_ in page=1;Task{await load()}}
            .onChange(of:status){_ in page=1;Task{await load()}}
            .refreshable{await load()}
            .sheet(item:$selected){row in StudioCommentReports(comment:row,canResolve:result?.canResolve == true).environmentObject(api)}
            .confirmationDialog("Yorum kalıcı olarak kaldırılacak.",isPresented:Binding(get:{removal != nil},set:{if !$0{removal=nil}}),titleVisibility:.visible,presenting:removal){row in Button("Kalıcı olarak kaldır",role:.destructive){Task{await remove(row)}}}
            .alert(item:$confirmation){row in
                Alert(title:Text(row.readerDeletedAt==nil ? "Yorumu gizle":"Yorumu geri yükle"),primaryButton:.default(Text("Onayla")){Task{await change(row)}},secondaryButton:.cancel())
            }
    }
    private func load() async {
        let requested=(query,status,scope,page,seriesFilter,chapterFilter)
        loading=true;defer{loading=false}
        do {
            let response=try await api.studioComments(query:requested.0,status:requested.1,scope:requested.2,page:requested.3,seriesId:requested.4,chapterId:requested.5)
            guard requested.0==query,requested.1==status,requested.2==scope,requested.3==page,requested.4==seriesFilter,requested.5==chapterFilter else{return}
            result=response;message=nil
        }catch{message=error.localizedDescription}
    }
    private func pin(_ row:StudioComment) async {do{try await api.studioPinComment(id:row.id,pinned:row.pinned != 1);await load()}catch{message=error.localizedDescription}}
    private func remove(_ row:StudioComment) async {do {try await api.studioRemoveComment(id:row.id);await load()}catch{message=error.localizedDescription}}
    private func change(_ row:StudioComment) async {
        do {try await api.studioCommentVisibility(id:row.id,hidden:row.readerDeletedAt==nil);await load()}
        catch{message=error.localizedDescription}
    }
}
private struct StudioCommentReports:View {
    @EnvironmentObject private var api:ManhweliaAPI
    @Environment(\.dismiss) private var dismiss
    let comment:StudioComment
    let canResolve:Bool
    @State private var rows:[StudioReport]=[]
    @State private var error:String?
    var body:some View {
        NavigationStack {
            List {
                if let error {Text(error).foregroundStyle(MWTheme.danger)}
                ForEach(rows){row in
                    VStack(alignment:.leading,spacing:8) {
                        Text(row.username ?? "Okuyucu").font(MWType.card)
                        Text(row.reason).font(MWType.body)
                        Text(row.status=="pending" ? "Bekliyor":"Sonuçlandı").font(MWType.chapter)
                        if canResolve && row.status=="pending" {Button("Sonuçlandır"){Task{await resolve(row)}}}
                    }.listRowBackground(MWTheme.surface)
                }
                if rows.isEmpty {Text("Rapor bulunmuyor.").font(MWType.secondary)}
            }.scrollContentBackground(.hidden).background(MWTheme.background)
            .navigationTitle("Yorum raporları").toolbar{Button("Kapat"){dismiss()}}
            .task{await load()}
        }
    }
    private func load() async {do{rows=try await api.studioReports(id:comment.id).items;error=nil}catch{self.error=error.localizedDescription}}
    private func resolve(_ row:StudioReport) async {do{try await api.studioResolveReport(id:row.id);await load()}catch{self.error=error.localizedDescription}}
}

struct StudioModerationPage:Decodable {let items:[StudioModerationLog];let more:Bool}
struct StudioModerationLog:Decodable,Identifiable {
    let id:Int
    let action:String
    let targetType:String?
    let targetId:Int?
    let createdAt:String?
    let actor:String?
    var label:String {
        switch action {
        case "COMMENT_PINNED":return "Yorum sabitlendi"
        case "COMMENT_UNPINNED":return "Sabitleme kaldırıldı"
        case "COMMENT_REMOVED":return "Yorum kaldırıldı"
        case "COMMENT_HIDDEN":return "Yorum gizlendi"
        case "COMMENT_RESTORED":return "Yorum geri yüklendi"
        case "COMMENT_REPORT_RESOLVED":return "Rapor sonuçlandı"
        case "COMMENTS_LOCKED":return "Yorumlar kapatıldı"
        case "COMMENTS_UNLOCKED":return "Yorumlar açıldı"
        default:return action
        }
    }
}
struct StudioModerationHistory:View {
    @EnvironmentObject private var api:ManhweliaAPI
    @State private var rows:[StudioModerationLog]=[]
    @State private var more=false
    @State private var page=0
    @State private var busy=false
    @State private var error:String?
    var body:some View {
        List {
            if let error {Text(error).foregroundStyle(MWTheme.danger)}
            ForEach(rows){row in VStack(alignment:.leading,spacing:6){Text(row.label).font(MWType.card);Text((row.actor ?? "Sistem")+" · "+(row.createdAt ?? "")).font(MWType.chapter).foregroundStyle(MWTheme.muted)}.listRowBackground(MWTheme.surface)}
            if more {Button("Daha fazla"){Task{await load()}}.disabled(busy)}
            if busy{ProgressView()}
            if rows.isEmpty && !busy && error==nil{Text("İşlem kaydı yok.")}
        }.scrollContentBackground(.hidden).background(MWTheme.background).navigationTitle("Moderasyon geçmişi").task{if page==0{await load()}}
    }
    private func load() async {guard !busy else{return};busy=true;defer{busy=false};do {let result=try await api.studioModerationLogs(page:page+1);rows+=result.items;more=result.more;page+=1;error=nil}catch{self.error=error.localizedDescription}}
}
