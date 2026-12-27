import SwiftUI

enum MWTheme {
    static let background = Color(red: 0.085, green: 0.098, blue: 0.15)
    static let surface = Color(red: 0.14, green: 0.155, blue: 0.225)
    static let purple = Color(red: 0.78, green: 0.64, blue: 1.0)
    static let mint = Color(red: 0.38, green: 0.94, blue: 0.82)
    static let accent = LinearGradient(colors: [Color(red: 0.44, green: 0.26, blue: 0.94), Color(red: 0.63, green: 0.28, blue: 0.88)], startPoint: .leading, endPoint: .trailing)
    static let muted = Color(red: 0.72, green: 0.75, blue: 0.84)
    static let backdrop = LinearGradient(colors: [Color(red: 0.13, green: 0.14, blue: 0.20), background, background], startPoint: .topLeading, endPoint: .bottomTrailing)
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
        .toolbarBackground(MWTheme.background, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .background(MWTheme.background)
    }
}
