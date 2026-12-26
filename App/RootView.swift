import SwiftUI

enum MWTheme {
    static let background = Color(red: 0.066, green: 0.074, blue: 0.128)
    static let surface = Color(red: 0.125, green: 0.14, blue: 0.214)
    static let purple = Color(red: 0.78, green: 0.64, blue: 1.0)
    static let mint = Color(red: 0.38, green: 0.94, blue: 0.82)
    static let accent = LinearGradient(colors: [Color(red: 0.44, green: 0.26, blue: 0.94), Color(red: 0.63, green: 0.28, blue: 0.88)], startPoint: .leading, endPoint: .trailing)
    static let muted = Color(red: 0.72, green: 0.75, blue: 0.84)
    static let backdrop = LinearGradient(colors: [Color(red: 0.20, green: 0.16, blue: 0.31), background, background], startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct RootView: View {
    var body: some View {
        TabView {
            NavigationStack { HomeView() }
                .tabItem { Label("Ana sayfa", systemImage: "house.fill") }
            NavigationStack { CatalogView() }
                .tabItem { Label("Keşfet", systemImage: "safari.fill") }
            NavigationStack { SavedLibraryView() }
                .tabItem { Label("Kütüphane", systemImage: "books.vertical.fill") }
            NavigationStack { AccountView() }
                .tabItem { Label("Hesap", systemImage: "person.crop.circle.fill") }
        }
        .tint(MWTheme.purple)
        .toolbarBackground(MWTheme.surface, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .background(MWTheme.background)
    }
}
