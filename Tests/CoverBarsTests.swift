import XCTest
import UIKit
@testable import Manhwelia

final class CoverBarsTests: XCTestCase {
    private func artwork(bar: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 200, height: 360), format: format).image { context in
            UIColor.black.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 200, height: 360))
            UIColor.systemIndigo.setFill()
            context.fill(CGRect(x: 0, y: bar, width: 200, height: 360 - 2 * bar))
        }
    }

    func testPairedBlackBarsTrimmedForPresentation() {
        let original = artwork(bar: 30)
        let result = CoverBars.trim(original)
        XCTAssertEqual(result.size.width, original.size.width)
        XCTAssertLessThan(result.size.height, original.size.height)
        XCTAssertGreaterThanOrEqual(result.size.height, 300)
        XCTAssertEqual(original.size.height, 360)
    }

    func testArtworkWithoutBarsPreservesSize() {
        let original = artwork(bar: 0)
        XCTAssertEqual(CoverBars.trim(original).size, original.size)
    }

    func testSolidBlackIsNotCropped() {
        let original = artwork(bar: 180)
        XCTAssertEqual(CoverBars.trim(original).size, original.size)
    }
}
