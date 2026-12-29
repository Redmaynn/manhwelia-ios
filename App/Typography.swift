import SwiftUI
import UIKit
import CoreText

enum MWType {
    static let large = Font.custom("Inter-Bold", size: 28, relativeTo: .title)
    static let screen = Font.custom("Inter-SemiBold", size: 22, relativeTo: .title2)
    static let section = Font.custom("Inter-SemiBold", size: 19, relativeTo: .title3)
    static let card = Font.custom("Inter-SemiBold", size: 15, relativeTo: .headline)
    static let body = Font.custom("Inter-Regular", size: 14, relativeTo: .body)
    static let button = Font.custom("Inter-SemiBold", size: 14, relativeTo: .callout)
    static let secondary = Font.custom("Inter-Regular", size: 13, relativeTo: .footnote)
    static let chapter = Font.custom("Inter-Medium", size: 12, relativeTo: .caption)
    static let rank = Font.custom("Inter-Bold", size: 64, relativeTo: .largeTitle)
    static func spotlight(_ size: CGFloat = 26) -> Font {
        .custom("Inter-Bold", size: size, relativeTo: .title)
    }
    @MainActor static func install() {
        for weight in ["Regular","Medium","SemiBold","Bold"] {
            if let url = Bundle.main.url(forResource: "Inter-" + weight, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
        if let tab = UIFont(name:"Inter-Medium", size:11) {
            for state in [UIControl.State.normal, .selected] {
                UITabBarItem.appearance().setTitleTextAttributes([.font:tab], for:state)
            }
        }
        if let title = UIFont(name:"Inter-SemiBold", size:19) {
            UINavigationBar.appearance().titleTextAttributes = [.font:title]
        }
        if let large = UIFont(name:"Inter-Bold", size:28) {
            UINavigationBar.appearance().largeTitleTextAttributes = [.font:large]
        }
    }
}
