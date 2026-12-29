import XCTest
import UIKit
import CoreText
@testable import Manhwelia

final class TypographyTests: XCTestCase {
    @MainActor func testTurkishGlyphs() throws {
        for weight in ["Regular","Medium","SemiBold","Bold"] {
            let font = try XCTUnwrap(UIFont(name:"Inter-" + weight,size:14))
            let chars = Array("çğıİöşüÇĞIÖŞÜ".utf16)
            var glyphs = [CGGlyph](repeating:0,count:chars.count)
            XCTAssertTrue(CTFontGetGlyphsForCharacters(font as CTFont,chars,&glyphs,chars.count))
        }
    }
}
