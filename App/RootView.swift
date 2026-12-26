import SwiftUI

enum MWTheme {
    static let background = Color(red: 0.055, green: 0.035, blue: 0.09)
    static let surface = Color(red: 0.105, green: 0.065, blue: 0.16)
    static let purple = Color(red: 0.72, green: 0.39, blue: 1.0)
    static let muted = Color(red: 0.68, green: 0.64, blue: 0.75)
}

struct RootView: View {
    var body: some View {
        TabView {
            NavigationStack { HomeView() }
                .tabItem { Label("Ana sayfa", systemImage: "house.fill") }
            NavigationStack { CatalogView() }
                .tabItem { Label("Keşfet", systemImage: "sparkles.magnifyingglass") }
            NavigationStack { LibraryView() }
                .tabItem { Label("Kütüphane", systemImage: "books.vertical") }
            NavigationStack { AccountView() }
                .tabItem { Label("Hesap", systemImage: "person.crop.circle") }
        }
        .tint(MWTheme.purple)
        .toolbarBackground(MWTheme.surface, for: .tabBar)
        .background(MWTheme.background)
    }
}
