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

    /// 非 BMP 字符(代理对,如 emoji)不得因逐 UTF-16 码元重建而重复输出
    func testEscapeHtmlNonBMPCharacters() {
        // 无可转义字符:快速路径直接返回原串
        XCTAssertEqual(Escaping.escapeHtml("😀"), "😀")
        XCTAssertEqual(Escaping.escapeHtml("a😀b"), "a😀b")
        // emoji 在第一个可转义字符之前(前缀切片路径)
        XCTAssertEqual(Escaping.escapeHtml("😀<"), "😀&lt;")
        // emoji 在第一个可转义字符之后(逐字符 append 路径,曾经重复输出)
        XCTAssertEqual(Escaping.escapeHtml("<😀>"), "&lt;😀&gt;")
        XCTAssertEqual(Escaping.escapeHtml("a\"b😀c"), "a&quot;b😀c")
        XCTAssertEqual(Escaping.escapeHtml("&😀&"), "&amp;😀&amp;")
        // 多个 emoji 与转义字符交错
        XCTAssertEqual(Escaping.escapeHtml("😀<😀>😀"), "😀&lt;😀&gt;😀")
        // 组合序列(多标量字素簇)保持完整
        XCTAssertEqual(Escaping.escapeHtml("<👍🏽"), "&lt;👍🏽")
    }
}
