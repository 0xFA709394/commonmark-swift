#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class MarkdownEmbeddedContentTests: XCTestCase {

    func testTableModelStoresValues() {
        let header = [NSAttributedString(string: "H")]
        let rows = [[NSAttributedString(string: "a")]]
        let model = MarkdownTableModel(header: header, alignmentValues: [.left, .natural], rows: rows)
        XCTAssertEqual(model.header.count, 1)
        XCTAssertEqual(model.alignmentValues, [.left, .natural])
        XCTAssertEqual(model.rows.count, 1)
        XCTAssertEqual(model.rows[0][0].string, "a")
    }

    func testImageModelStoresValues() {
        let url = URL(string: "https://example.com/a.png")!
        let model = MarkdownImageModel(url: url, altText: "alt", width: NSNumber(value: 200), height: nil)
        XCTAssertEqual(model.url, url)
        XCTAssertEqual(model.altText, "alt")
        XCTAssertEqual(model.width?.doubleValue, 200)
        XCTAssertNil(model.height)
    }

    func testAttachmentArchiveRoundTripPreservesContentID() {
        let id = UUID()
        let attachment = EmbeddedTextAttachment(contentID: id)
        let data = NSKeyedArchiver.archivedData(withRootObject: attachment)
        let decoded = NSKeyedUnarchiver.unarchiveObject(with: data) as? EmbeddedTextAttachment
        XCTAssertEqual(decoded?.contentID, id)
    }
}
#endif
