import SwiftUI
import UIKit

enum MWTheme {
    static let background = Color.spotlightHex("#0C0914")
    static let soft = Color.spotlightHex("#110D1D")
    static let surface = Color.spotlightHex("#181226")
    static let raised = Color.spotlightHex("#211832")
    static let primary = Color.spotlightHex("#8B5CF6")
    static let deep = Color.spotlightHex("#7C3AED")
    static let purple = Color.spotlightHex("#B794FF")
    static let lavender = Color.spotlightHex("#D8C4FF")
    static let ink = Color.spotlightHex("#F8F7FC")
    static let muted = Color.spotlightHex("#ADA6BF")
    static let faint = Color.spotlightHex("#9188A4")
    static let border = Color.spotlightHex("#2D2340")
    static let gold = Color.spotlightHex("#F8C65C")
    static let mint = Color.spotlightHex("#42D6A4")
    static let danger = Color.spotlightHex("#FF7087")
    static let heading = MWType.section
    static let caption = MWType.chapter
    static let gutter: CGFloat = 16, gap: CGFloat = 12, radius: CGFloat = 12
    static let coverRatio: CGFloat = 2.0 / 3.0
    static let motion = Animation.easeOut(duration: 0.2)
    static let lineGap: CGFloat = 4, iconSize: CGFloat = 18
    static let accent = LinearGradient(colors:[primary,deep],startPoint:.topLeading,endPoint:.bottomTrailing)
    static let backdrop = LinearGradient(colors:[raised,soft,background,background],startPoint:.topLeading,endPoint:.bottom)
}

struct PressFeedback:ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduced
    func makeBody(configuration:Configuration)->some View{
        configuration.label.opacity(configuration.isPressed ? 0.82:1)
            .scaleEffect(configuration.isPressed && !reduced ? 0.97:1)
            .animation(reduced ? nil:MWTheme.motion,value:configuration.isPressed)
    }
}

struct ShelfHeading:View {
    let title:String
    init(_ title:String){self.title=title}
    var body:some View {
        HStack(spacing:9){
            Capsule().fill(MWTheme.accent).frame(width:4,height:18)
            Text(title).font(MWType.section).tracking(-0.4).foregroundStyle(MWTheme.ink)
        }
    }
}

struct RootView: View {
    @AppStorage("mw-accent") private var accent = "Mor"
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var selection = 0
    var body: some View {
        TabView(selection: $selection) {
            NavigationStack { HomeView() }
                .tabItem { Label("Ana sayfa", systemImage: selection == 0 ? "house.fill" : "house") }.tag(0)
            NavigationStack { CatalogView() }
                .tabItem { Label("Keşfet", systemImage: selection == 1 ? "safari.fill" : "safari") }.tag(1)
            NavigationStack { SavedLibraryView() }
                .tabItem { Label("Kütüphane", systemImage: selection == 2 ? "books.vertical.fill" : "books.vertical") }.tag(2)
            NavigationStack { AccountView(onGuest: { selection = 1 }) }
                .tabItem { Label("Hesap", systemImage: selection == 3 ? "person.crop.circle.fill" : "person.crop.circle") }.tag(3)
        }
        .animation(reduced ? nil:MWTheme.motion,value:selection)
        .onChange(of: selection) { _ in UISelectionFeedbackGenerator().selectionChanged() }
        .tint(accent == "Nane" ? MWTheme.mint : accent == "Altın" ? MWTheme.gold : MWTheme.purple)
        .toolbarBackground(MWTheme.soft, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .background(MWTheme.background)
    }
}
