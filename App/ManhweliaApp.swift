import SwiftUI

@main
struct ManhweliaApp: App {
    @StateObject private var api = ManhweliaAPI.shared
    @Environment(\.scenePhase) private var phase

    init() { MWType.install() }
    var body: some Scene {
        WindowGroup {
            RootView().font(MWType.body).environment(\.locale, Locale(identifier:"tr_TR")).environmentObject(api).preferredColorScheme(.dark)
                .task { await api.loadSession() }
                .onChange(of:phase){value in if value == .active && api.user != nil { Task{await api.loadSession()} }}
        }
    }
}
