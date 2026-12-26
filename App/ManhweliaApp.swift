import SwiftUI

@main
struct ManhweliaApp: App {
    @StateObject private var api = ManhweliaAPI.shared

    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(api).preferredColorScheme(.dark)
                .task { await api.loadSession() }
        }
    }
}
