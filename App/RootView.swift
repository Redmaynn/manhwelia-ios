import SwiftUI
import UIKit

enum MWTheme {
    static let gold = Color(red: 0.96, green: 0.78, blue: 0.42)
    static let raised = Color(red: 0.125, green: 0.145, blue: 0.212)
    static let heading = MWType.section
    static let caption = MWType.chapter
    static let gutter: CGFloat = 16, gap: CGFloat = 12, radius: CGFloat = 8
    static let coverRatio: CGFloat = 2.0 / 3.0
    static let motion = Animation.easeOut(duration: 0.2)
    static let lineGap: CGFloat = 4, iconSize: CGFloat = 18
    static let background = Color(red: 0.043, green: 0.051, blue: 0.078)
    static let surface = Color(red: 0.094, green: 0.110, blue: 0.161)
    static let purple = Color(red: 0.714, green: 0.604, blue: 1.0)
    static let mint = Color(red: 0.38, green: 0.94, blue: 0.82)
    static let accent = LinearGradient(colors: [Color(red: 0.44, green: 0.26, blue: 0.94), Color(red: 0.63, green: 0.28, blue: 0.88)], startPoint: .leading, endPoint: .trailing)
    static let muted = Color(red: 0.72, green: 0.75, blue: 0.84)
    static let backdrop = LinearGradient(colors: [Color(red: 0.067, green: 0.078, blue: 0.118), background, background], startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct RootView: View {
    @AppStorage("mw-accent") private var accent = "Mor"
    @State private var selection = 0
    var body: some View {
        TabView(selection: $selection) {
            NavigationStack { HomeView() }
                .tabItem { Label("Ana sayfa", systemImage: selection == 0 ? "house.fill" : "house") }.tag(0)
            NavigationStack { CatalogView() }
                .tabItem { Label("Keşfet", systemImage: "magnifyingglass") }.tag(1)
            NavigationStack { SavedLibraryView() }
                .tabItem { Label("Kütüphane", systemImage: selection == 2 ? "books.vertical.fill" : "books.vertical") }.tag(2)
            NavigationStack { AccountView(onGuest: { selection = 1 }) }
                .tabItem { Label("Hesap", systemImage: selection == 3 ? "person.crop.circle.fill" : "person.crop.circle") }.tag(3)
        }
        .onChange(of: selection) { _ in UISelectionFeedbackGenerator().selectionChanged() }
        .tint(accent == "Nane" ? MWTheme.mint : accent == "Altın" ? MWTheme.gold : MWTheme.purple)
        .toolbarBackground(MWTheme.background, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .background(MWTheme.background)
    }
}
