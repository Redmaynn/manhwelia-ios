import XCTest
@testable import Manhwelia

final class UpdateTests: XCTestCase {
    func testVersionAndDeferral() {
        let now = Date()
        let item = PublishedBuild(build:20,bytes:2000)
        for version in [0,20,21] {
            XCTAssertFalse(item.eligible(version,deferred:0,until:.distantPast,now:now))
        }
        XCTAssertFalse(item.eligible(19,deferred:20,until:now.addingTimeInterval(80000),now:now))
        XCTAssertTrue(item.eligible(19,deferred:20,until:now,now:now))
        XCTAssertTrue(item.eligible(18,deferred:19,until:now.addingTimeInterval(80000),now:now))
    }
    func testDownload() {
        let item = PublishedBuild(build:20,bytes:2000)
        func check(_ code:Int, _ bytes:Int, _ mime:String = "application/octet-stream") -> Bool {
            item.matches(HTTPURLResponse(url:item.download,statusCode:code,httpVersion:nil,
                         headerFields:["Content-Length":String(bytes),"Content-Type":mime])!)
        }
        XCTAssertTrue(check(200,2000))
        XCTAssertFalse(check(404,2000))
        XCTAssertFalse(check(200,2000,"text/html"))
        XCTAssertFalse(check(200,1000))
    }
}
