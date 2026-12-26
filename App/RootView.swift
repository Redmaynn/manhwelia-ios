import SwiftUI

enum MWTheme {
    static let background = Color(red: 0.075, green: 0.09, blue: 0.15)
    static let surface = Color(red: 0.15, green: 0.16, blue: 0.23)
    static let purple = Color(red: 0.78, green: 0.64, blue: 1.0)
    static let muted = Color(red: 0.72, green: 0.75, blue: 0.84)
    static let backdrop = LinearGradient(colors: [Color(red: 0.20, green: 0.16, blue: 0.31), background, background], startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct RootView: View {
    var body: some View {
        TabView {
            NavigationStack { HomeView() }
                .tabItem { Label("Ana sayfa", systemImage: "house.fill") }
            NavigationStack { CatalogView() }
                .tabItem { Label("Keşfet", systemImage: "magnifyingglass") }
            NavigationStack { SavedLibraryView() }
                .tabItem { Label("Kütüphane", systemImage: "books.vertical") }
            NavigationStack { AccountView() }
                .tabItem { Label("Hesap", systemImage: "person.crop.circle") }
        }
        .tint(MWTheme.purple)
        .toolbarBackground(MWTheme.surface, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .background(MWTheme.background)
    }
}
