import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import UIKit

struct SpotlightStudio: View {
    var kind="spotlight"
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var config: SpotlightConfiguration?
    @State private var catalog: [SeriesCard] = []
    @State private var editing: SpotlightBanner?
    @State private var settings = SpotlightSettings()
    @State private var busy = false
    @State private var message: String?
    @State private var scope="Tümü"
    @State private var deleteTarget: SpotlightBanner?
    var body: some View {
        List {
            if let message { Text(message).foregroundStyle(.orange); Button("Yenile") { Task { await load() } } }
            if let config {
                if kind=="spotlight" {
                Section("Vitrin ayarları") {
                    Toggle("Vitrini göster", isOn: $settings.enabled)
                    Stepper("Geçiş: \(settings.interval) sn", value: $settings.interval, in: 3...20)
                    Stepper("En fazla \(settings.maxActive) aktif banner", value: $settings.maxActive, in: 1...10)
                    Button("Değişiklikleri kaydet") { Task { await mutate(.init(revision: config.revision, action: "settings", settings: settings)) } }.disabled(settings == config.settings)
                }
                }
                Section(kind=="promo" ? "Duyuru görselleri":"Öne çıkan seriler") {
                    Picker("Durum",selection:$scope){
                        Text("Tümü").tag("Tümü")
                        Text("Taslak").tag("Taslak")
                        Text("Planlı").tag("Planlandı")
                        Text("Canlı").tag("Yayında")
                    }.pickerStyle(.segmented)
                    let filtered=config.items.filter{($0.kind ?? "spotlight")==kind && (scope=="Tümü" || status($0).hasPrefix(scope))}
                    if filtered.isEmpty { Text(scope=="Tümü" ? "Henüz banner oluşturulmadı." : "Bu durumda kayıt yok.").foregroundStyle(MWTheme.muted) }
                    ForEach(filtered) { banner in
                        Button { editing = banner } label: {
                            VStack(alignment:.leading,spacing: 10) {
                                let series = catalog.first { Int($0.id) == banner.seriesId }
                                RemoteArtwork(url: api.url(banner.image.isEmpty ? series?.bannerUrl ?? series?.coverUrl : banner.image),focusX:banner.focusX,focusY:banner.focusY,zoom:banner.zoom)
                                    .aspectRatio(banner.aspect=="21:9" ? 21.0/9.0:16.0/9.0,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:12))
                                VStack(alignment: .leading) {
                                    Text(banner.title.isEmpty ? series?.title ?? "Seri" : banner.title).font(MWType.card).lineLimit(2)
                                    Label(status(banner),systemImage:status(banner).hasPrefix("Yayında") ? "checkmark.circle.fill":"clock").font(MWType.chapter).foregroundStyle(status(banner).hasPrefix("Yayında") ? MWTheme.mint:MWTheme.lavender)
                                }

                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) { deleteTarget = banner } label: { Label("Sil", systemImage: "trash") }
                            Button { duplicate(banner) } label: { Label("Kopyala",systemImage: "plus.square.on.square") }.tint(.indigo)
                        }
                        .contextMenu {
                            Button("Düzenle") { editing = banner }
                            Button("Kopyala") { duplicate(banner) }
                            Button("Sil",role: .destructive) { deleteTarget = banner }
                        }
                    }.onMove { offsets,target in
                        guard scope=="Tümü" else{return}
                        var group=filtered.map(\.id);group.move(fromOffsets:offsets,toOffset:target);var iterator=group.makeIterator();let ids=config.items.map{($0.kind ?? "spotlight")==kind ? (iterator.next() ?? $0.id):$0.id}
                        Task { await mutate(.init(revision: config.revision, action: "order", ids: ids)) }
                    }
                    Button {
                        if let first=catalog.first, let id=Int(first.id) { var b=SpotlightBanner(seriesId:id);b.kind=kind;editing=b }
                    } label: { Label(kind=="promo" ? "Yeni promosyon":"Yeni Spotlight",systemImage:"plus.circle.fill") }.disabled(catalog.isEmpty)
                }
            } else if busy { ProgressView("Studio yükleniyor…") }
        }
        .navigationTitle(kind=="promo" ? "Banner yönetimi":"Spotlight yönetimi").navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton().disabled(scope != "Tümü") }
        .scrollContentBackground(.hidden).background(MWTheme.background)
        .disabled(busy)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item:$editing) { banner in
            SpotlightEditor(initial:banner,catalog:catalog,library:Array(Set((config?.items ?? []).flatMap{[$0.image,$0.logo]}.filter{!$0.isEmpty})).sorted()) { saved in
                guard let config else { return }
                let updated=try await api.changeSpotlight(.init(revision:config.revision,action:"save",item:saved))
                self.config=updated;settings=updated.settings
            }.environmentObject(api)
        }
        .alert("Banner silinsin mi?",isPresented:Binding(get:{deleteTarget != nil},set:{if !$0 {deleteTarget=nil}})) {
            Button("Sil",role:.destructive) {
                guard let target=deleteTarget,let config else{return}
                deleteTarget=nil
                Task { await mutate(.init(revision:config.revision,action:"delete",id:target.id)); if message == nil { DraftMedia.clear(target.id) } }
            }
            Button("Vazgeç",role:.cancel){deleteTarget=nil}
        }
    }
    private func status(_ b: SpotlightBanner)->String {
        let now=Int(Date().timeIntervalSince1970)
        let label:String
        if b.state=="draft"{label="Taslak"}else if b.state=="hidden"{label="Gizli"}
        else if let start=b.startAt,start>now{label="Planlandı"}else if let end=b.endAt,end<=now{label="Süresi doldu"}else{label="Yayında"}
        return label+" · "+(b.platform=="both" ? "Web ve iOS" : b.platform=="web" ? "Web" : "iOS")
    }
    private func duplicate(_ banner:SpotlightBanner){var copy=banner;copy.id=UUID().uuidString.lowercased();copy.state="draft";copy.startAt=nil;copy.endAt=nil;editing=copy}
    private func load() async {
        busy=true;message=nil;defer{busy=false}
        do{async let a=api.studioSpotlight();async let b=api.discover();let (c,rows)=try await(a,b);config=c;settings=c.settings;catalog=rows}
        catch{if !Task.isCancelled{message=error.localizedDescription}}
    }
    private func mutate(_ change:SpotlightMutation) async {
        busy=true;message=nil;defer{busy=false}
        do{let c=try await api.changeSpotlight(change);config=c;settings=c.settings}catch{message=error.localizedDescription}
    }
}
private enum DraftMedia {
    static func path(_ id:String,_ slot:String)throws->URL {
        let root=try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true).appendingPathComponent("SpotlightDrafts",isDirectory:true)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        return root.appendingPathComponent(id+"-"+slot)
    }
    static func load(_ id:String,_ slot:String)->Data? { guard let url=try? path(id,slot) else{return nil};return try? Data(contentsOf:url) }
    static func save(_ data:Data?,_ id:String,_ slot:String)throws {
        let url=try path(id,slot)
        if let data{try data.write(to:url,options:[.atomic,.completeFileProtection])}
        else if FileManager.default.fileExists(atPath:url.path){try FileManager.default.removeItem(at:url)}
    }
    static func clear(_ id:String){try? save(nil,id,"image");try? save(nil,id,"logo")}
}
private struct SpotlightEditor:View {
    @EnvironmentObject private var api:ManhweliaAPI
    @Environment(\.dismiss) private var dismiss
    @State private var banner:SpotlightBanner
    let catalog:[SeriesCard]
    let library:[String]
    let save:(SpotlightBanner)async throws->Void
    @State private var query=""
    @State private var photo:PhotosPickerItem?
    @State private var logo:PhotosPickerItem?
    @State private var imageBytes:Data?
    @State private var logoBytes:Data?
    @State private var files=false
    @State private var slot="image"
    @State private var wide=false
    @State private var sourcePreview=false
    @State private var busy=false
    @State private var message:String?
    @State private var transferProgress=0.0
    @State private var operation:Task<Void,Never>?
    init(initial:SpotlightBanner,catalog:[SeriesCard],library:[String],save:@escaping(SpotlightBanner)async throws->Void){
        _banner=State(initialValue:initial);self.catalog=catalog;self.library=library;self.save=save
        _imageBytes=State(initialValue:DraftMedia.load(initial.id,"image"));_logoBytes=State(initialValue:DraftMedia.load(initial.id,"logo"))
    }
    var selected:SeriesCard?{catalog.first{Int($0.id)==banner.seriesId}}
    var body:some View{
        NavigationStack {
            Form {
                Section { ShelfHeading("Canlı önizleme")
                    if let selected{
                        SpotlightSlide(banner:banner,item:selected,interactive:false,localImage:imageBytes.flatMap{UIImage(data:$0)},localLogo:logoBytes.flatMap{UIImage(data:$0)})
                            .frame(maxWidth:wide ? 430:330).frame(height:sourcePreview ? (banner.aspect=="21:9" ? 146:192) : 406).clipShape(RoundedRectangle(cornerRadius:12)).frame(maxWidth:.infinity)
                    }
                    HStack {
                        Button("Ortala"){banner.focusX=0.5;banner.focusY=0.5;banner.zoom=1}
                        Spacer()
                        Text("Odak "+Int(banner.focusX*100).formatted()+" / "+Int(banner.focusY*100).formatted()).font(MWType.chapter).foregroundStyle(MWTheme.muted)
                    }
                    Toggle("Geniş telefon önizlemesi",isOn:$wide)
                    Toggle("Yatay kaynak önizlemesi",isOn:$sourcePreview)
                }
                Section("Seri bilgileri"){
                    TextField("Seri ara",text:$query)
                    Picker("Seri",selection:$banner.seriesId){
                        ForEach(catalog.filter{Int($0.id)==banner.seriesId||query.isEmpty||$0.title.localizedCaseInsensitiveContains(query)}){Text($0.title).tag(Int($0.id) ?? 0)}
                    }
                    if let selected{
                        Text([selected.type,selected.status].compactMap{$0}.joined(separator:" · ")).font(MWType.chapter)
                        Text(selected.topics.joined(separator:" · ")).font(MWType.chapter)
                        if let score=selected.ratingAvg{Text("Puan: \(score.formatted())")}
                        if let number=api.latestNumber(selected.id){Text("Son bölüm: \(number.formatted())")}
                    }
                    TextField("Özel başlık",text:$banner.title)
                    TextField("Özel açıklama",text:$banner.description,axis:.vertical).lineLimit(2...4)
                    TextField("Tanıtım etiketi",text:$banner.tag)
                }
                Section("Görseller"){
                    TextField("Banner bağlantısı (HTTPS)",text:$banner.image).textInputAutocapitalization(.never).autocorrectionDisabled()
                    PhotosPicker(selection:$photo,matching:.images){Label("Galeriden görsel seç",systemImage:"photo")}
                    Button("Dosyalardan görsel seç"){slot="image";files=true}
                    Menu("Mevcut medya kütüphanesi"){
                        ForEach(catalog){series in
                            if let url=api.url(series.bannerUrl ?? series.coverUrl){Button(series.title){banner.image=url.absoluteString;imageBytes=nil}}
                        }
                    }
                    if !library.isEmpty{Menu("Studio medya kütüphanesi"){ForEach(library,id:\.self){url in Button(URL(string:url)?.lastPathComponent ?? url){banner.image=url;imageBytes=nil}}}}
                    Button("Serinin görselini kullan"){banner.image="";imageBytes=nil}
                    TextField("Logo bağlantısı (HTTPS)",text:$banner.logo).textInputAutocapitalization(.never).autocorrectionDisabled()
                    PhotosPicker(selection:$logo,matching:.images){Label("Galeriden logo seç",systemImage:"photo")}
                    Button("Dosyalardan logo seç"){slot="logo";files=true}
                    Button("Logoyu kaldır"){logoBytes=nil;banner.logo=""}
                    Picker("Kaynak oranı",selection:$banner.aspect){Text("16:9").tag("16:9");Text("21:9").tag("21:9")}
                    slider("Yatay odak",$banner.focusX,0...1)
                    slider("Dikey odak",$banner.focusY,0...1)
                    slider("Yakınlaştırma",$banner.zoom,1...2)
                    Text("Görseller yayınlanana kadar bu cihazda saklanır.").font(MWType.chapter)
                }
                Section("Tasarım"){
                    Picker("Başlık konumu",selection:$banner.titlePosition){alignments}
                    slider("Başlık boyutu",$banner.titleSize,22...38)
                    TextField("Başlık rengi (#RRGGBB)",text:$banner.titleColor)
                    Toggle("Açıklama",isOn:$banner.showDescription)
                    Toggle("Seri puanı",isOn:$banner.showRating)
                    Toggle("Türler",isOn:$banner.showGenres)
                    Toggle("Son bölüm",isOn:$banner.showChapter)
                    slider("Karartma",$banner.shade,0.35...0.95)
                    Picker("Karartma yönü",selection:$banner.gradient){Text("Alttan").tag("bottom");Text("Soldan").tag("leading");Text("Sağdan").tag("trailing")}
                    Picker("Buton konumu",selection:$banner.buttonPosition){alignments}
                    TextField("Okuma düğmesi metni",text:$banner.buttonText)
                    TextField("Vurgu rengi (#RRGGBB)",text:$banner.accent)
                    Toggle("Favorilere ekle düğmesi",isOn:$banner.showFavorite)
                    Toggle("Seri bilgisi düğmesi",isOn:$banner.showDetails)
                }
                if banner.kind=="promo" {
                    Section("Yönlendirme"){
                        Picker("Hedef",selection:Binding(get:{banner.destination ?? "series"},set:{banner.destination=$0})){Text("Seri").tag("series");Text("Bölüm").tag("chapter");Text("Harici bağlantı").tag("external")}
                        if banner.destination=="chapter"{TextField("Bölüm kimliği",value:$banner.chapterId,format:.number).keyboardType(.numberPad)}
                        if banner.destination=="external"{TextField("Güvenli HTTPS bağlantısı",text:Binding(get:{banner.externalUrl ?? ""},set:{banner.externalUrl=$0})).textInputAutocapitalization(.never)}
                        Picker("Konum",selection:Binding(get:{banner.placement ?? "top"},set:{banner.placement=$0})){Text("Üst").tag("top");Text("Orta").tag("middle");Text("Alt").tag("bottom")}
                    }
                }
                Section("Yayınlama"){
                    Picker("Görünürlük",selection:$banner.platform){Text("iOS").tag("mobile");Text("Web").tag("web");Text("Her ikisi").tag("both")}
                    schedule("Planlı başlangıç",$banner.startAt)
                    schedule("Planlı bitiş",$banner.endAt)
                    Button { operation=Task{await persist("published")} } label: { Label("Yayınla",systemImage:"paperplane.fill").font(MWType.card).foregroundStyle(MWTheme.mint) }
                    Button { operation=Task{await persist("draft")} } label: { Label("Taslak olarak kaydet",systemImage:"square.and.pencil") }
                    Button { operation=Task{await persist("hidden")} } label: { Label("Yayından kaldır",systemImage:"eye.slash") }
                    if let message{Text(message).foregroundStyle(.orange)}
                    if busy{ProgressView(value:transferProgress){Text(transferProgress>=1 ? "Sunucuda doğrulanıyor…":"Görsel aktarımı")}currentValueLabel:{Text("%\(Int(transferProgress*100))")}}
                }
            }.scrollContentBackground(.hidden).background(MWTheme.background).disabled(busy)
            .navigationTitle("Vitrini düzenle").navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.cancellationAction){Button(busy ? "İptal et":"Kapat"){if busy{operation?.cancel()}else{dismiss()}}}}
            .interactiveDismissDisabled(busy)
            .task(id:photo){if let photo{await choose(photo,"image")}}
            .task(id:logo){if let logo{await choose(logo,"logo")}}
            .fileImporter(isPresented:$files,allowedContentTypes:[.image]){selection in
                do{let url=try selection.get();let access=url.startAccessingSecurityScopedResource();defer{if access{url.stopAccessingSecurityScopedResource()}};let size=try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0;guard size>0&&size<=8*1024*1024 else{throw ManhweliaError.server("En fazla 8 MB.")};try accept(Data(contentsOf:url),slot)}
                catch{message=error.localizedDescription}
            }
        }
    }
    private var alignments:some View{Group{Text("Sol").tag("leading");Text("Orta").tag("center");Text("Sağ").tag("trailing")}}
    private func slider(_ name:String,_ value:Binding<Double>,_ range:ClosedRange<Double>)->some View{VStack(alignment:.leading){Text(name);Slider(value:value,in:range)}}
    private func schedule(_ name:String,_ field:Binding<Int?>)->some View{
        VStack(alignment:.leading){
            Toggle(name,isOn:Binding(get:{field.wrappedValue != nil},set:{field.wrappedValue=$0 ? Int(Date().timeIntervalSince1970):nil}))
            if field.wrappedValue != nil{DatePicker(name,selection:Binding(get:{Date(timeIntervalSince1970:Double(field.wrappedValue ?? 0))},set:{field.wrappedValue=Int($0.timeIntervalSince1970)}))}
        }
    }
    private func accept(_ data:Data,_ slot:String)throws{
        guard !data.isEmpty,data.count<=8*1024*1024,UIImage(data:data) != nil else{throw ManhweliaError.server("Geçerli görsel gerekli. En fazla 8 MB.")}
        let signature=Array(data.prefix(12))
        let supported=signature.starts(with:[255,216,255])||signature.starts(with:[137,80,78,71,13,10,26,10])||(signature.count==12&&String(bytes:signature[0..<4],encoding:.ascii)=="RIFF"&&String(bytes:signature[8..<12],encoding:.ascii)=="WEBP")
        let normalized:Data
        if supported{normalized=data}else if let image=UIImage(data:data),let converted=slot=="logo" ? image.pngData():image.jpegData(compressionQuality:0.95),converted.count<=8*1024*1024{normalized=converted}else{throw ManhweliaError.server("JPG, PNG veya WebP gerekli.")}
        if slot=="image"{imageBytes=normalized}else{logoBytes=normalized};message=nil
    }
    private func choose(_ item:PhotosPickerItem,_ slot:String)async{
        do{if let data=try await item.loadTransferable(type:Data.self){try accept(data,slot)}}catch{if !Task.isCancelled{message=error.localizedDescription}}
    }
    private func persist(_ state:String)async{
        guard selected != nil else{return}
        busy=true;message=nil;transferProgress=0;defer{busy=false;operation=nil}
        do{
            var updated=banner;updated.state=state
            if state=="published"{
                let total=max(1,(imageBytes?.count ?? 0)+(logoBytes?.count ?? 0))
                if let imageBytes{updated.image=try await api.uploadSpotlight(imageBytes){fraction in Task{@MainActor in transferProgress=fraction*Double(imageBytes.count)/Double(total)}}}
                if let logoBytes{let offset=imageBytes?.count ?? 0;updated.logo=try await api.uploadSpotlight(logoBytes){fraction in Task{@MainActor in transferProgress=(Double(offset)+fraction*Double(logoBytes.count))/Double(total)}}}
            }else{try DraftMedia.save(imageBytes,banner.id,"image");try DraftMedia.save(logoBytes,banner.id,"logo")}
            try Task.checkCancellation();transferProgress=1
            try await save(updated)
            if state=="published"{DraftMedia.clear(banner.id)}
            dismiss()
        }catch{message=error.localizedDescription}
    }
}
