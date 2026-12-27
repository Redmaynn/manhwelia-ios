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
    @State private var selection = 0
    var body: some View {
        TabView(selection: $selection) {
            NavigationStack { HomeView() }
                .tabItem { Label("Ana sayfa", systemImage: selection == 0 ? "house.fill" : "house") }.tag(0)
            NavigationStack { CatalogView() }
                .tabItem { Label("Keşfet", systemImage: "magnifyingglass") }.tag(1)
            NavigationStack { SavedLibraryView() }
                .tabItem { Label("Kütüphane", systemImage: selection == 2 ? "books.vertical.fill" : "books.vertical") }.tag(2)
            NavigationStack { AccountView() }
                .tabItem { Label("Hesap", systemImage: selection == 3 ? "person.crop.circle.fill" : "person.crop.circle") }.tag(3)
        }
        .tint(MWTheme.purple)
        .toolbarBackground(MWTheme.background, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .background(MWTheme.background)
    }
}
