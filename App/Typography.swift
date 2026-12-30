import SwiftUI
import UIKit
import CoreText

enum MWType {
    static let large = Font.custom("Manrope-Bold", size: 30, relativeTo: .title)
    static let screen = Font.custom("Manrope-SemiBold", size: 24, relativeTo: .title2)
    static let section = Font.custom("Manrope-SemiBold", size: 19, relativeTo: .title3)
    static let card = Font.custom("Manrope-SemiBold", size: 15, relativeTo: .headline)
    static let body = Font.custom("Inter-Regular", size: 15, relativeTo: .body)
    static let button = Font.custom("Manrope-SemiBold", size: 15, relativeTo: .callout)
    static let secondary = Font.custom("Inter-Regular", size: 14, relativeTo: .footnote)
    static let chapter = Font.custom("Inter-Medium", size: 12, relativeTo: .caption)
    static let rank = Font.custom("Manrope-Bold", size: 64, relativeTo: .largeTitle)
    static func spotlight(_ size: CGFloat = 26) -> Font {
        .custom("Manrope-Bold", size: size, relativeTo: .title)
    }
    @MainActor static func install() {
        for weight in ["Regular","Medium","SemiBold","Bold"] {
            if let url = Bundle.main.url(forResource: "Inter-" + weight, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
        for weight in ["SemiBold","Bold"] {
            if let url=Bundle.main.url(forResource:"Manrope-"+weight,withExtension:"ttf"){
                CTFontManagerRegisterFontsForURL(url as CFURL,.process,nil)
            }
        }
        let appearance=UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor=UIColor(MWTheme.soft)
        appearance.shadowColor=UIColor(MWTheme.border)
        UITabBar.appearance().standardAppearance=appearance
        UITabBar.appearance().scrollEdgeAppearance=appearance
        UITabBar.appearance().unselectedItemTintColor=UIColor(MWTheme.faint)
        if let tab = UIFont(name:"Inter-Medium", size:12) {
            for state in [UIControl.State.normal, .selected] {
                UITabBarItem.appearance().setTitleTextAttributes([.font:tab], for:state)
            }
        }
        if let title = UIFont(name:"Manrope-SemiBold", size:19) {
            UINavigationBar.appearance().titleTextAttributes = [.font:title]
        }
        if let large = UIFont(name:"Manrope-Bold", size:28) {
            UINavigationBar.appearance().largeTitleTextAttributes = [.font:large]
        }
    }
}
