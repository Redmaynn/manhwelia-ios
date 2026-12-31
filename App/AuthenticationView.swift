import SwiftUI
import UIKit

struct AuthenticationView: View {
    let onGuest: () -> Void
    @Binding var success: String?
    let scroll: ScrollViewProxy
    @EnvironmentObject private var api: ManhweliaAPI
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    private enum Field { case username, identifier, password, repeatPassword, code }
    @FocusState private var focus: Field?
    @State private var registering = false
    @State private var identifier = ""
    @State private var username = ""
    @State private var password = ""
    @State private var confirmation = ""
    @State private var visible = false
    @State private var confirmVisible = false
    @State private var accepted = false
    @State private var secondFactor = false
    @State private var code = ""
    @State private var token: String?
    @State private var challenge = 0
    @State private var busy = false
    @State private var message: String?
    @State private var help = false
    @State private var covers: [UIImage] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            masthead.id("auth-hero")
            Text(secondFactor ? "Girişini doğrula" : registering ? "Aramıza katıl" : "Tekrar hoş geldin")
                .font(MWType.screen).fixedSize(horizontal:false,vertical:true)
            Text(secondFactor ? "Doğrulama veya kurtarma kodunu gir." : registering ? "Favorilerini tek bir yerde topla." : "Favori serilerin ve okuma geçmişin seni bekliyor.")
                .font(MWType.secondary).foregroundStyle(MWTheme.muted).padding(.top,-6)
            fields.disabled(busy)
            if let message {
                Text(message).font(MWType.secondary).foregroundStyle(MWTheme.danger)
                    .fixedSize(horizontal:false,vertical:true)
            }
            Button(action: submit) {
                HStack(spacing:8) {
                    if busy { ProgressView().tint(.white) }
                    Text(busy ? "Lütfen bekle…" : registering ? "Hesap oluştur" : secondFactor ? "Kodu doğrula" : "Giriş yap")
                    if !busy { Image(systemName:"arrow.right").accessibilityHidden(true) }
                }.font(MWType.button).foregroundStyle(.white).frame(maxWidth:.infinity,minHeight:50)
                    .background(LinearGradient(colors:[Color(red:0.55,green:0.27,blue:1),Color(red:0.66,green:0.33,blue:0.97)],startPoint:.leading,endPoint:.trailing), in:RoundedRectangle(cornerRadius:14))
            }.id("auth-submit").buttonStyle(AuthPress()).disabled(busy || !ready).opacity(ready || busy ? 1 : 0.72)
            HStack(spacing:6) {
                Text(registering ? "Zaten üye misin?" : "Hesabın yok mu?").foregroundStyle(MWTheme.muted)
                Button(registering ? "Giriş yap" : "Hesap oluştur", action: toggleMode)
                    .font(MWType.button).tint(MWTheme.purple).frame(minHeight:44)
            }.font(MWType.secondary).frame(maxWidth:.infinity).disabled(busy)
            if !registering {
                Button { focus = nil; password = ""; identifier = ""; code = ""; secondFactor = false; visible = false; token = nil; challenge += 1; onGuest() } label: {
                    Label("Misafir olarak devam et",systemImage:"book").frame(maxWidth:.infinity,minHeight:44)
                }.font(MWType.button).tint(MWTheme.muted).disabled(busy)
            }
            Divider()
        }
        .task {
            // Only reuse public covers that the home tab has already fetched.
            for _ in 0..<5 {
                covers = api.cachedCovers
                if covers.count >= 3 { break }
                do { try await Task.sleep(nanoseconds:400_000_000) } catch { return }
            }
        }
        .task(id:focus) {
            guard focus == .password || focus == .code || focus == .repeatPassword else { return }
            do { try await Task.sleep(nanoseconds:350_000_000) } catch { return }
            scroll.scrollTo(registering ? "confirm-field" : "auth-submit", anchor:.bottom)
        }
        .onChange(of:message) { value in
            if let value { UIAccessibility.post(notification:.announcement,argument:value) }
        }
        .onChange(of:username) { _ in message = nil }
        .onChange(of:identifier) { _ in message = nil }
        .onChange(of:password) { _ in message = nil }
        .onChange(of:code) { _ in message = nil }
        .toolbar { ToolbarItemGroup(placement:.keyboard) { Spacer(); Button("Bitti") { focus = nil } } }
        .sheet(isPresented:$help) { recovery }
    }

    private var masthead: some View {
        GeometryReader { geo in
            ZStack(alignment:.bottomLeading) {
                Color.clear.overlay {
                    if covers.count >= 3 {
                        HStack(spacing:8) {
                            ForEach(covers.indices,id:\.self) { i in
                                Image(uiImage:covers[i]).resizable().scaledToFill()
                                    .frame(width:max(115,geo.size.width * 1.27 / CGFloat(covers.count)),height:geo.size.height+54)
                                    .clipShape(RoundedRectangle(cornerRadius:14)).offset(y:i.isMultiple(of:2) ? -26 : 8)
                            }
                        }.rotationEffect(.degrees(-9)).offset(y:12)
                    } else { Image("HomeArtwork").resizable().scaledToFill() }
                }.clipped().accessibilityHidden(true)
                LinearGradient(colors:[Color.clear,MWTheme.soft.opacity(0.04),MWTheme.background.opacity(0.48),MWTheme.background],startPoint:.top,endPoint:.bottom)
                Brand().padding(.leading,20).padding(.bottom,6)
            }
        }.frame(height:focus == nil ? (registering ? 220 : 300) : 48).padding(.horizontal,-20).padding(.top,-20)
    }

    private func row<Content:View>(_ id: Field, _ icon: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing:10) {
            Image(systemName:icon).frame(width:20).foregroundStyle(focus == id ? MWTheme.purple : MWTheme.muted)
                .accessibilityHidden(true)
            content()
        }.font(MWType.body).textInputAutocapitalization(.never).autocorrectionDisabled()
            .padding(.horizontal,12).frame(minHeight:52)
            .background(focus == id ? MWTheme.raised:MWTheme.surface,in:RoundedRectangle(cornerRadius:13))
            .overlay { RoundedRectangle(cornerRadius:13).stroke(focus == id ? MWTheme.purple : MWTheme.border,lineWidth:1) }
    }

    private func secret(_ id:Field, _ label:String, _ value:Binding<String>, _ reveal:Binding<Bool>) -> some View {
        row(id,"lock") {
            Group {
                if reveal.wrappedValue { TextField(label,text:value,prompt:Text(label).foregroundColor(MWTheme.muted)) }
                else { SecureField(label,text:value,prompt:Text(label).foregroundColor(MWTheme.muted)) }
            }.focused($focus,equals:id).textContentType(registering ? .newPassword : .password)
                .onSubmit { if id == .password && registering { focus = .repeatPassword } else { submit() } }
            Button {
                reveal.wrappedValue.toggle()
                DispatchQueue.main.async { focus = id }
            } label: {
                Image(systemName:reveal.wrappedValue ? "eye.slash" : "eye").frame(width:44,height:44)
            }.tint(MWTheme.muted).accessibilityLabel(reveal.wrappedValue ? "Şifreyi gizle" : "Şifreyi göster")
        }
    }

    @ViewBuilder private var fields: some View {
        if registering {
            row(.username,"person") {
                TextField("Kullanıcı adı",text:$username,prompt:Text("Kullanıcı adı").foregroundColor(MWTheme.muted)).focused($focus,equals:.username)
                    .textContentType(.username).submitLabel(.next).onSubmit { focus = .identifier }
            }
            if !validUser { hint("3–24 karakter · A–Z, a–z, 0–9 veya _", !username.isEmpty) }
        }
        row(.identifier,registering ? "envelope" : "at") {
            TextField(registering ? "E-posta" : "E-posta veya kullanıcı adı",text:$identifier,prompt:Text(registering ? "E-posta" : "E-posta veya kullanıcı adı").foregroundColor(MWTheme.muted))
                .focused($focus,equals:.identifier).keyboardType(registering ? .emailAddress : .default)
                .textContentType(registering ? .emailAddress : .username).submitLabel(.next).onSubmit { focus = .password }
        }
        if registering && !identifier.isEmpty && !validEmail { hint("Geçerli bir e-posta adresi gir.",true) }
        secret(.password,"Şifre",$password,$visible)
        if registering {
            hint(password.utf8.count > 72 ? "Şifre 72 baytı geçemez." : "En az 8 karakter kullan.", !validPassword && !password.isEmpty)
            secret(.repeatPassword,"Şifreyi tekrar gir",$confirmation,$confirmVisible).id("confirm-field")
            if !confirmation.isEmpty && !matches { hint("Şifreler eşleşmiyor.",true) }
            Toggle("Kullanım koşullarını kabul ediyorum",isOn:$accepted).font(MWType.secondary).tint(MWTheme.purple)
            Link("Kullanım koşullarını oku",destination:URL(string:"https://manhwelia.com/legal#terms")!).font(MWType.secondary)
        } else {
            if secondFactor {
                row(.code,"shield") {
                    TextField("Doğrulama veya kurtarma kodu",text:$code,prompt:Text("Doğrulama veya kurtarma kodu").foregroundColor(MWTheme.muted)).focused($focus,equals:.code).textContentType(.oneTimeCode)
                }
            }
            Button("Şifremi unuttum") { focus = nil; help = true }
                .font(MWType.secondary).tint(MWTheme.purple).frame(maxWidth:.infinity,minHeight:44,alignment:.trailing).padding(.vertical,-8)
        }
        if api.authCapabilities?.turnstileEnabled == true {
            if let key = api.authCapabilities?.turnstileSiteKey {
                TurnstileView(siteKey:key,token:$token).id(challenge).frame(height:70)
            } else { hint("Güvenlik doğrulaması şu anda kullanılamıyor.",true) }
        }
    }
    private func hint(_ text:String,_ error:Bool) -> some View {
        Text(text).font(MWType.secondary).foregroundStyle(error ? Color.orange : MWTheme.muted).padding(.top,-6)
    }
    private var recovery: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                Brand()
                Text("Hesabına erişemiyor musun?").font(MWType.screen)
                Text("Şifre desteği için hesabına kayıtlı e-posta adresinden bize yaz. Şifreni veya doğrulama kodunu paylaşma.")
                    .font(MWType.body).lineSpacing(4).foregroundStyle(MWTheme.muted)
                Text("contact@manhwelia.com").textSelection(.enabled).font(MWType.card)
                Link(destination:URL(string:"mailto:contact@manhwelia.com?subject=Manhwelia%20hesap%20destek")!) {
                    Label("E-posta yaz",systemImage:"envelope").frame(maxWidth:.infinity,minHeight:48)
                        .foregroundStyle(.white).background(MWTheme.accent,in:RoundedRectangle(cornerRadius:10))
                }
                Button("Girişe dön") { help = false }.frame(maxWidth:.infinity,minHeight:44)
            }.font(MWType.button).padding(24)
        }.background(MWTheme.backdrop.ignoresSafeArea()).presentationDetents([.medium,.large]).presentationDragIndicator(.visible)
    }
    private var user: String { username.trimmingCharacters(in:.whitespacesAndNewlines) }
    private var login: String { identifier.trimmingCharacters(in:.whitespacesAndNewlines) }
    private var validUser: Bool { (3...24).contains(user.count) && user.range(of:"^[a-zA-Z0-9_]+$",options:.regularExpression) != nil }
    private var validEmail: Bool { login.count <= 254 && login.range(of:"^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$",options:.regularExpression) != nil }
    private var validPassword: Bool { password.count >= 8 && password.utf8.count <= 72 }
    private var matches: Bool { password.utf8.elementsEqual(confirmation.utf8) }
    private var ready: Bool {
        if api.authCapabilities?.turnstileEnabled == true && (token == nil || api.authCapabilities?.turnstileSiteKey == nil) { return false }
        if registering { return validUser && validEmail && validPassword && matches && accepted }
        return !login.isEmpty && !password.isEmpty && (!secondFactor || !code.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
    }
    private func toggleMode() {
        guard !busy else { return }
        focus = nil
        password = ""; confirmation = ""; code = ""; secondFactor = false
        visible = false; confirmVisible = false; accepted = false; message = nil
        if !validEmail { identifier = "" }
        token = nil; challenge += 1
        withAnimation(reducedMotion ? nil : MWTheme.motion) { registering.toggle(); scroll.scrollTo("auth-hero",anchor:.top) }
    }
    private func submit() {
        guard ready, !busy else { return }
        busy = true; focus = nil; message = nil
        Task { @MainActor in
            defer { busy = false; token = nil; challenge += 1 }
            do {
                if registering {
                    try await api.register(username:user,email:login,password:password,acceptTerms:accepted,turnstileToken:token)
                } else {
                    let done = try await api.login(identifier:login,password:password,totpCode:secondFactor ? code : nil,turnstileToken:token)
                    if !done { visible = false; secondFactor = true; focus = .code; return }
                }
                password = ""; confirmation = ""; code = ""
                success = registering ? "Hesabın oluşturuldu." : "Giriş yaptın."
            } catch { message = error.localizedDescription }
        }
    }
}

private struct AuthPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed && !reducedMotion ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1).animation(reducedMotion ? nil : .easeOut(duration:0.13),value:configuration.isPressed)
    }
}
