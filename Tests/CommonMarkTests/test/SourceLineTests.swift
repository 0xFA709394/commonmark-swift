import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/SourceLineTest.java
///
/// 偏差说明:越界参数(StringIndexOutOfBoundsException)的 2 个用例在 Swift 中由
/// precondition 强制(不可捕获),不移植。
final class SourceLineTests: XCTestCase {

    func testSubstring() {
        let line = SourceLine(content: "abcd", span: SourceSpan(lineIndex: 3, columnIndex: 10, inputIndex: 13, length: 4))

        assertSourceLine(line.substring(0, 4), "abcd", SourceSpan(lineIndex: 3, columnIndex: 10, inputIndex: 13, length: 4))
        assertSourceLine(line.substring(0, 3), "abc", SourceSpan(lineIndex: 3, columnIndex: 10, inputIndex: 13, length: 3))
        assertSourceLine(line.substring(0, 2), "ab", SourceSpan(lineIndex: 3, columnIndex: 10, inputIndex: 13, length: 2))
        assertSourceLine(line.substring(0, 1), "a", SourceSpan(lineIndex: 3, columnIndex: 10, inputIndex: 13, length: 1))
        assertSourceLine(line.substring(0, 0), "", nil)

        assertSourceLine(line.substring(1, 4), "bcd", SourceSpan(lineIndex: 3, columnIndex: 11, inputIndex: 14, length: 3))
        assertSourceLine(line.substring(1, 3), "bc", SourceSpan(lineIndex: 3, columnIndex: 11, inputIndex: 14, length: 2))

        assertSourceLine(line.substring(3, 4), "d", SourceSpan(lineIndex: 3, columnIndex: 13, inputIndex: 16, length: 1))
        assertSourceLine(line.substring(4, 4), "", nil)
    }

    private func assertSourceLine(
        _ sourceLine: SourceLine, _ expectedContent: String, _ expectedSourceSpan: SourceSpan?
    ) {
        XCTAssertEqual(sourceLine.content, expectedContent)
        XCTAssertEqual(sourceLine.sourceSpan, expectedSourceSpan)
    }
}
