import XCTest
import SwiftUI
@testable import Manhwelia

final class ReaderGeometryTests:XCTestCase {
    @MainActor func testLongChapterRestoresAnchorWithoutZoom(){
        let key="reader-test-"+UUID().uuidString
        defer{UserDefaults.standard.removeObject(forKey:key)}
        let c=ChapterCanvas(urls:Array(repeating:nil,count:500),page:35,jump:UUID(),key:key,vertical:true,gap:0,speed:0,doubleTap:true,magnification:2.5,zoomChanged:{_ in},onTap:{},onPosition:{_ in},ready:{_ in},limit:{},end:{_ in},footer:nil)
        let v=PageViewport(c)
        v.frame=CGRect(x:0,y:0,width:390,height:760)
        v.setNeedsLayout();v.layoutIfNeeded()
        let y=v.contentOffset.y+150
        v.contentOffset.y=y
        v.setZoomScale(4,animated:false)
        v.contentOffset=CGPoint(x:500,y:y*4)
        for _ in 0..<10 {
            v.setZoomScale(4,animated:false)
            v.setZoomScale(1.04,animated:false)
            v.contentOffset=CGPoint(x:6,y:(y+380)*v.zoomScale-380)
            v.settle()
            XCTAssertEqual(v.contentOffset.y,y,accuracy:1)
            XCTAssertEqual(v.contentOffset.x,0,accuracy:0.01)
            v.contentOffset.y+=100
            XCTAssertEqual(v.contentOffset.y,y+100,accuracy:1)
        }
        v.setZoomScale(4,animated:false)
        v.contentOffset=CGPoint(x:500,y:y*4)
        v.dispose()
        let reopened=PageViewport(c)
        reopened.frame=v.frame
        reopened.setNeedsLayout();reopened.layoutIfNeeded()
        XCTAssertEqual(reopened.zoomScale,1)
        XCTAssertEqual(reopened.contentOffset.x,0)
        XCTAssertEqual(reopened.contentOffset.y,y,accuracy:1)
        let mounted=reopened.subviews.flatMap{$0.subviews}.filter{$0 is UIImageView}
        XCTAssertLessThan(mounted.count,10)
        reopened.dispose()
    }

    @MainActor func testContinuousAppendPreservesCommentOffset() {
        let key=UUID().uuidString
        defer{UserDefaults.standard.removeObject(forKey:key)}
        let jump=UUID()
        func config(_ count:Int)->ChapterCanvas {
            var markers:[Int:AnyView]=[2:AnyView(Color.clear.frame(height:240))]
            if count>2 {markers[4]=AnyView(Color.clear.frame(height:240))}
            return ChapterCanvas(urls:Array(repeating:nil,count:count),page:1,jump:jump,key:key,vertical:true,gap:0,
                speed:0,doubleTap:true,magnification:2.5,zoomChanged:{_ in},onTap:{},onPosition:{_ in},
                ready:{_ in},limit:{},end:{_ in},footer:nil,breaks:markers)
        }
        let view=PageViewport(config(2))
        view.frame=CGRect(x:0,y:0,width:320,height:320)
        view.setNeedsLayout();view.layoutIfNeeded()
        let firstEnd:CGFloat=2*round(320/0.56)
        view.contentOffset.y=firstEnd-120
        let before=view.contentOffset.y
        view.update(config(4));view.setNeedsLayout();view.layoutIfNeeded()
        XCTAssertEqual(view.contentOffset.y,before,accuracy:1)
        XCTAssertGreaterThan(view.contentSize.height,firstEnd*2+400)
        view.contentOffset.y=firstEnd+240+60
        XCTAssertGreaterThan(view.contentOffset.y,firstEnd+240)
        view.contentOffset.y=before
        XCTAssertEqual(view.contentOffset.y,before,accuracy:1)
        view.dispose()
    }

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
