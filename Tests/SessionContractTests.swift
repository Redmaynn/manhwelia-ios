import XCTest
@testable import Manhwelia

final class SessionContractTests:XCTestCase{
    func testSessionTokenFormatAndExpiry(){
        XCTAssertFalse(NativeSessionCookie(token:"invalid",expires:Date().addingTimeInterval(100)).valid)
        XCTAssertFalse(NativeSessionCookie(token:String(repeating:"a",count:64),expires:Date().addingTimeInterval(-1)).valid)
        XCTAssertTrue(NativeSessionCookie(token:String(repeating:"a",count:64),expires:Date().addingTimeInterval(100)).valid)
    }
}
