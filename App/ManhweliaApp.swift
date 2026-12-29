import SwiftUI

@main
struct ManhweliaApp: App {
    @StateObject private var api = ManhweliaAPI.shared
    @Environment(\.scenePhase) private var phase

    @StateObject private var updates = UpdateCheck()
    @Environment(\.openURL) private var openURL

    init() { MWType.install() }
    var body: some Scene {
        WindowGroup {
            RootView().font(MWType.body).environment(\.locale, Locale(identifier:"tr_TR")).environmentObject(api).preferredColorScheme(.dark)
                .task { await api.loadSession() }
                .task(id:phase) { if phase == .active { await updates.check() } }
                .alert(item:$updates.offer) { item in
                    Alert(title: Text("Manhwelia'nın yeni sürümü çıktı"),
                          message: Text("Yeni sürümü indirip imzalayarak yükleyebilirsin."),
                          primaryButton: .default(Text("Güncelle")) { openURL(item.download) },
                          secondaryButton: .cancel(Text("Daha sonra")) { updates.remindTomorrow(item) })
                }
                .onChange(of:phase){value in if value == .active && api.user != nil { Task{await api.loadSession()} }}
        }
    }
}
