import XCTest
import UIKit
import CoreText
@testable import Manhwelia

final class TypographyTests: XCTestCase {
    @MainActor func testTurkishGlyphs() throws {
        for name in ["Inter-Regular","Inter-Medium","Inter-SemiBold","Inter-Bold","Manrope-SemiBold","Manrope-Bold"] {
            let font = try XCTUnwrap(UIFont(name:name,size:14))
            let chars = Array("çğıİöşüÇĞIÖŞÜ".utf16)
            var glyphs = [CGGlyph](repeating:0,count:chars.count)
            XCTAssertTrue(CTFontGetGlyphsForCharacters(font as CTFont,chars,&glyphs,chars.count))
        }
    }
}
