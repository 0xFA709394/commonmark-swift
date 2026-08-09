import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/internal/util/EscapingTest.java
final class EscapingTests: XCTestCase {

    func testEscapeHtml() {
        XCTAssertEqual(Escaping.escapeHtml("nothing to escape"), "nothing to escape")
        XCTAssertEqual(Escaping.escapeHtml("&"), "&amp;")
        XCTAssertEqual(Escaping.escapeHtml("<"), "&lt;")
        XCTAssertEqual(Escaping.escapeHtml(">"), "&gt;")
        XCTAssertEqual(Escaping.escapeHtml("\""), "&quot;")
        XCTAssertEqual(Escaping.escapeHtml("< start"), "&lt; start")
        XCTAssertEqual(Escaping.escapeHtml("end >"), "end &gt;")
        XCTAssertEqual(Escaping.escapeHtml("< both >"), "&lt; both &gt;")
        XCTAssertEqual(Escaping.escapeHtml("< middle & too >"), "&lt; middle &amp; too &gt;")
    }
}
