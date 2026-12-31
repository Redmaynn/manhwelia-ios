import SwiftUI

struct StudioDashboard:View{
    @EnvironmentObject private var api:ManhweliaAPI
    @State private var data:StudioDashboardData?
    @State private var message:String?
    var body:some View{
        ScrollView{
            VStack(alignment:.leading,spacing:16){
                Text("Yayın merkezi").font(MWType.large).tracking(-0.7)
                NavigationLink{StudioAssets(preview:true)}label:{Label("Vitrini önizle",systemImage:"play.rectangle.fill").font(MWType.button).padding(12).frame(maxWidth:.infinity).background(MWTheme.accent,in:RoundedRectangle(cornerRadius:12))}
                if let data{
                    VStack(spacing:10){
                    HStack(spacing:12){metric("Seriler",data.seriesCount,"books.vertical");metric("Bölümler",data.chapterCount,"book")}
                    HStack(spacing:12){metric("Spotlight",data.activeSpotlights,"sparkles.tv");metric("Duyurular",data.activePromotions,"megaphone")}
                    HStack(spacing:12){metric("Taslak",data.drafts,"square.and.pencil");metric("Planlanan",data.scheduled,"calendar.badge.clock")}
                    }
                }else if let message{Text(message).foregroundStyle(.orange);Button("Tekrar dene"){Task{await load()}}}else{ProgressView()}
                Divider()
                ShelfHeading("Vitrin ve yayın")
                NavigationLink{SpotlightStudio(kind:"spotlight")}label:{row("Spotlight yönetimi","Öne çıkan serileri düzenle","sparkles.tv")}
                NavigationLink{SpotlightStudio(kind:"promo")}label:{row("Banner yönetimi","Duyurular, etkinlikler ve bağlantılar","megaphone")}
                NavigationLink{HomeLayoutEditor()}label:{row("Ana sayfa düzenleyicisi","Sıralama, görünürlük ve koleksiyonlar","rectangle.3.group")}
                Divider()
                ShelfHeading("Kaynaklar ve denetim")
                NavigationLink{StudioComments()}label:{row("Yorum merkezi","Yorumlar, raporlar ve görünürlük","text.bubble")}
                NavigationLink{StudioAssets()}label:{row("Medya kütüphanesi","Yayındaki görseller ve taslaklar","photo.on.rectangle")}

                NavigationLink{StudioHistory()}label:{row("Yayın geçmişi","Önceki sürüme dön","clock.arrow.circlepath")}
            }.padding(16)
        }.background(MWTheme.background).navigationTitle("Manhwelia Studio").navigationBarTitleDisplayMode(.inline)
        .buttonStyle(.plain).task{await load()}.refreshable{await load()}
    }
    private func metric(_ title:String,_ count:Int,_ icon:String)->some View{
        VStack(alignment:.leading,spacing:6){Text(count.formatted()).font(MWType.screen.monospacedDigit()).foregroundStyle(MWTheme.ink);Label(title,systemImage:icon).font(MWType.chapter).foregroundStyle(MWTheme.lavender)}
            .frame(maxWidth:.infinity,alignment:.leading).padding(13).background(MWTheme.surface,in:RoundedRectangle(cornerRadius:10))
    }
    private func row(_ title:String,_ subtitle:String,_ icon:String)->some View{
        HStack(spacing:12){Image(systemName:icon).font(MWType.section).frame(width:40).foregroundStyle(MWTheme.purple);VStack(alignment:.leading,spacing:4){Text(title).font(MWType.card);Text(subtitle).font(MWType.chapter).foregroundStyle(MWTheme.muted)};Spacer();Image(systemName:"chevron.right").font(MWType.chapter)}
            .padding(.vertical,4).contentShape(Rectangle())
    }
    private func load()async{do{data=try await api.studioDashboard();message=nil}catch{message=error.localizedDescription}}
}

struct HomeLayoutEditor:View{
    @EnvironmentObject private var api:ManhweliaAPI
    @State private var sections:[HomeSection]=[]
    @State private var config:SpotlightConfiguration?
    @State private var series:[SeriesCard]=[]
    @State private var message:String?
    @State private var busy=false
    var body:some View{
        List{
            if let message{Text(message).foregroundStyle(.orange)}
            ForEach($sections){$section in
                VStack(alignment:.leading,spacing:8){
                    Toggle(section.label,isOn:$section.enabled)
                    TextField("Özel başlık",text:$section.title).font(MWType.body)
                    Stepper("Seri sayısı: \(section.limit ?? 10)",value:Binding(get:{section.limit ?? 10},set:{section.limit=$0}),in:1...30)
                    Picker("Kart görünümü",selection:Binding(get:{section.layout ?? "automatic"},set:{section.layout=$0})) {
                        Text("Otomatik").tag("automatic"); Text("Kapak").tag("poster"); Text("Sıralama").tag("ranking"); Text("Liste").tag("list")
                    }
                    if !["spotlight","promotions","continue","updates","genres","random"].contains(section.key){
                        NavigationLink("Seri seç (\(section.seriesIds.count))"){
                            List(series){item in
                                if let id=Int(item.id){Toggle(item.title,isOn:Binding(get:{section.seriesIds.contains(id)},set:{on in if on{if !section.seriesIds.contains(id){section.seriesIds.append(id)}}else{section.seriesIds.removeAll{$0==id}}}))}
                            }.navigationTitle("Koleksiyon")
                        }
                    }
                }
            }.onMove{sections.move(fromOffsets:$0,toOffset:$1)}.onDelete{sections.remove(atOffsets:$0)}
            Menu("Bölüm ekle") { ForEach(HomeSection.defaults.filter{candidate in !sections.contains{$0.key == candidate.key}}) { candidate in Button(candidate.label){sections.append(candidate)} } }
            Button("Özel koleksiyon oluştur"){sections.append(HomeSection(key:"collection-"+UUID().uuidString.lowercased(),title:"Yeni koleksiyon"))}
            Button("Varsayılan düzen"){sections=HomeSection.defaults}
            Button("Düzeni yayınla"){Task{await save()}}.disabled(config==nil||busy)
            if busy{ProgressView()}
        }.navigationTitle("Ana sayfa düzeni").toolbar{EditButton()}.task{await load()}
    }
    private func load()async{do{let c=try await api.studioSpotlight();config=c;sections=c.homeConfigured == false ? HomeSection.defaults : (c.home ?? HomeSection.defaults);series=try await api.discover()}catch{message=error.localizedDescription}}
    private func save()async{guard let config else{return};busy=true;defer{busy=false};do{self.config=try await api.changeSpotlight(.init(revision:config.revision,action:"home",home:sections));message="Düzen kaydedildi."}catch{message=error.localizedDescription}}
}
struct StudioAssets:View{
    @EnvironmentObject private var api:ManhweliaAPI
    var preview=false
    @State private var config:SpotlightConfiguration?
    @State private var rows:[SeriesCard]=[]
    @State private var message:String?
    var body:some View{
        ScrollView{
            LazyVStack(alignment:.leading,spacing:12){
                if let message{Text(message).foregroundStyle(.orange)}
                if let config{
                    ForEach(config.items){banner in
                        if let item=rows.first(where:{Int($0.id)==banner.seriesId}){
                            if preview{SpotlightSlide(banner:banner,item:item,interactive:false).frame(height:406).clipShape(RoundedRectangle(cornerRadius:12))}
                            else{HStack{RemoteArtwork(url:api.url(banner.image.isEmpty ? item.bannerUrl ?? item.coverUrl:banner.image)).frame(width:105,height:65).clipShape(RoundedRectangle(cornerRadius:8));VStack(alignment:.leading){Text(banner.title.isEmpty ? item.title:banner.title);if !banner.image.isEmpty{Text(banner.image).font(MWType.chapter).lineLimit(2).textSelection(.enabled)}};Spacer()}}
                        }
                    }
                    if config.items.isEmpty{Text("Henüz kayıtlı banner yok.").foregroundStyle(MWTheme.muted)}
                }
            }.padding(16)
        }.navigationTitle(preview ? "Canlı önizleme":"Medya kütüphanesi").background(MWTheme.background)
        .task{do{config=try await api.studioSpotlight();rows=try await api.discover()}catch{message=error.localizedDescription}}
    }
}
struct StudioHistory:View{
    @EnvironmentObject private var api:ManhweliaAPI
    @State private var data:StudioDashboardData?
    @State private var config:SpotlightConfiguration?
    @State private var confirm=false
    @State private var message:String?
    var body:some View{
        List{
            if let message{Text(message).foregroundStyle(.orange)}
            Button("Önceki yapılandırmayı geri yükle",role:.destructive){confirm=true}.disabled(config==nil)
            if let data{ForEach(data.logs){log in VStack(alignment:.leading){Text(log.action).font(MWType.card);Text(log.createdAt ?? "").font(MWType.chapter);if let details=log.details{Text(details).font(MWType.chapter).foregroundStyle(MWTheme.muted)}}}}
        }.navigationTitle("İşlem geçmişi").task{await load()}
        .confirmationDialog("Önceki vitrin geri yüklensin mi?",isPresented:$confirm){Button("Geri yükle",role:.destructive){Task{guard let config else{return};do{_ = try await api.changeSpotlight(.init(revision:config.revision,action:"rollback"));await load()}catch{message=error.localizedDescription}}}}
    }
    private func load()async{do{data=try await api.studioDashboard();config=try await api.studioSpotlight()}catch{message=error.localizedDescription}}
}
