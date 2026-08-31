import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/SourceSpanTest.java
///
/// 偏差说明:Java 版对越界参数抛 IndexOutOfBoundsException 的 5 个用例,
/// Swift 版用 precondition 强制(不可捕获),故不移植;边界校验逻辑与 Java 一致。
final class SourceSpanTests: XCTestCase {

    func testSubSpan() {
        let span = SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 5)

        XCTAssertEqual(span.subSpan(0), span)
        XCTAssertEqual(span.subSpan(0, 5), span)

        XCTAssertEqual(span.subSpan(1), SourceSpan(lineIndex: 1, columnIndex: 3, inputIndex: 4, length: 4))
        XCTAssertEqual(span.subSpan(2), SourceSpan(lineIndex: 1, columnIndex: 4, inputIndex: 5, length: 3))
        XCTAssertEqual(span.subSpan(3), SourceSpan(lineIndex: 1, columnIndex: 5, inputIndex: 6, length: 2))
        XCTAssertEqual(span.subSpan(4), SourceSpan(lineIndex: 1, columnIndex: 6, inputIndex: 7, length: 1))
        // Not sure if empty spans are useful, but it probably makes sense to mirror how substrings work
        XCTAssertEqual(span.subSpan(5), SourceSpan(lineIndex: 1, columnIndex: 7, inputIndex: 8, length: 0))

        XCTAssertEqual(span.subSpan(0, 5), SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 5))
        XCTAssertEqual(span.subSpan(0, 4), SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 4))
        XCTAssertEqual(span.subSpan(0, 3), SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 3))
        XCTAssertEqual(span.subSpan(0, 2), SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 2))
        XCTAssertEqual(span.subSpan(0, 1), SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 1))
        XCTAssertEqual(span.subSpan(0, 0), SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 0))

        XCTAssertEqual(span.subSpan(1, 4), SourceSpan(lineIndex: 1, columnIndex: 3, inputIndex: 4, length: 3))
        XCTAssertEqual(span.subSpan(2, 3), SourceSpan(lineIndex: 1, columnIndex: 4, inputIndex: 5, length: 1))
    }
}
