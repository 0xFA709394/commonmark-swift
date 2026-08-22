#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class AttachmentPlaceholderTests: XCTestCase {

    func testPlaceholderImageNonNilForKnownIcons() {
        for icon in ["play.fill", "link", "square.dashed", "photo"] {
            let img = AttachmentPlaceholder.image(
                size: CGSize(width: 100, height: 100), icon: icon,
                tint: .secondaryLabel, label: nil)
            XCTAssertNotNil(img, "nil placeholder for icon \(icon)")
            XCTAssertEqual(img?.size, CGSize(width: 100, height: 100))
        }
    }

    func testPlaceholderFallsBackWhenSFSymbolMissing() {
        // 不存在的 SF Symbol 名:不应崩溃,回退为纯底色图(仍非 nil)
        let img = AttachmentPlaceholder.image(
            size: CGSize(width: 64, height: 48), icon: "this.does.not.exist",
            tint: .secondaryLabel, label: nil)
        XCTAssertNotNil(img)
    }

    func testPlaceholderZeroSizeUsesDefault() {
        let img = AttachmentPlaceholder.image(
            size: .zero, icon: "play.fill", tint: .secondaryLabel, label: nil)
        XCTAssertNotNil(img)
        XCTAssertGreaterThan(img!.size.width, 0)
    }
}
#endif
