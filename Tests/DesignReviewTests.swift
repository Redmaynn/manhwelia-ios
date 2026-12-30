import XCTest
import SwiftUI
@testable import Manhwelia

final class DesignReviewTests:XCTestCase {
    @MainActor func testRealLayouts() async throws {
        let api=ManhweliaAPI.shared
        let catalog=try await api.discover()
        let item=try XCTUnwrap(catalog.first)
        let artwork=Array(catalog.prefix(5)).compactMap{api.url($0.coverUrl)}
        for url in artwork { _ = try? await ArtworkCache.shared.image(from:url,thumbnail:true) }
        let scene=try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap{$0 as? UIWindowScene}.first)
        let window=UIWindow(windowScene:scene)
        window.windowLevel = .normal+1
        window.isHidden=false
        defer{window.isHidden=true;window.rootViewController=nil}
        let screens:[(String,AnyView)]=[
            ("Home",AnyView(HomeView())),("Library",AnyView(SavedLibraryView())),
            ("Discover",AnyView(CatalogView())),("Account",AnyView(AccountView())),
            ("Detail",AnyView(SeriesDetailView(series:item)))
        ]
        for (name,screen) in screens{
            for width:CGFloat in [320,360,390,430] {
                let height:CGFloat=width==320 ? 568:width*2.1
                let root=NavigationStack{screen}.font(MWType.body)
                    .environment(\.locale,Locale(identifier:"tr_TR")).environmentObject(api)
                    .tint(MWTheme.purple).preferredColorScheme(.dark).frame(width:width,height:height)
                let controller=UIHostingController(rootView:root)
                window.rootViewController=controller
                window.frame=CGRect(x:0,y:0,width:width,height:height)
                controller.view.frame=window.bounds
                try await Task.sleep(nanoseconds:width==320 ? 2_500_000_000:1_600_000_000)
                controller.view.layoutIfNeeded()
                let image=UIGraphicsImageRenderer(size:CGSize(width:width,height:height)).image{_ in
                    controller.view.drawHierarchy(in:CGRect(x:0,y:0,width:width,height:height),afterScreenUpdates:true)
                }
                let shot=XCTAttachment(image:image)
                shot.name="Review-\(Int(width))-\(name)"
                shot.lifetime = .keepAlways
                add(shot)
            }
        }
    }
}
