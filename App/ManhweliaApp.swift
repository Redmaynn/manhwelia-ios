import SwiftUI

@main
struct ManhweliaApp: App {
    @StateObject private var api = ManhweliaAPI.shared
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(api).preferredColorScheme(.dark)
                .task { await api.loadSession() }
                .onChange(of:phase){value in if value == .active && api.user != nil { Task{await api.loadSession()} }}
        }
    }
}
