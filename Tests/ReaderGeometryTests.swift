import XCTest
import SwiftUI
@testable import Manhwelia

final class ReaderGeometryTests:XCTestCase {
    @MainActor func testZoomAndLayout() throws {
        for width:CGFloat in [320,360,390,430] {
            let size=CGSize(width:width,height:9000)
            let window=CGSize(width:width,height:640)
            for _ in 0..<10 {
                XCTAssertEqual(ReaderGeometry.scale(4.2),4)
                XCTAssertEqual(ReaderGeometry.scale(1.045),1)
                XCTAssertEqual(ReaderGeometry.offset(CGPoint(x:240,y:1300),size:size,window:window,scale:1),CGPoint(x:0,y:1300))
                XCTAssertEqual(ReaderGeometry.offset(CGPoint(x:2000,y:200000),size:size,window:window,scale:4),CGPoint(x:3*width,y:35360))
            }
            let config=ChapterCanvas(urls:[],page:1,jump:UUID(),key:"test",vertical:false,gap:0,speed:0,doubleTap:true,magnification:2.5,zoomChanged:{_ in},onTap:{},onPosition:{_ in},ready:{_ in},limit:{},end:{_ in},footer:nil)
            let view=PageViewport(config)
            view.frame=CGRect(origin:.zero,size:window)
            view.setNeedsLayout();view.layoutIfNeeded()
            for _ in 0..<10 {
                view.setZoomScale(4,animated:false)
                XCTAssertEqual(view.zoomScale,4,accuracy:0.001)
                view.setZoomScale(1.03,animated:false)
                view.settle()
                XCTAssertEqual(view.zoomScale,1,accuracy:0.001)
                XCTAssertEqual(view.contentOffset.x,0,accuracy:0.01)
                XCTAssertEqual(view.contentSize.width,width,accuracy:0.01)
            }
            view.dispose()
        }
    }
}
