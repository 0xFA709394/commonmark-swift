import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/SourceSpanTest.java
///
/// 偏差说明:Java 版对越界参数抛 IndexOutOfBoundsException 的 5 个用例,
/// Swift 版用 precondition 强制(不可捕获),故不移植;边界校验逻辑与 Java 一致。
final class SourceSpanTests: XCTestCase {

    func testSubspan() {
        let span = SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 5)

        XCTAssertEqual(span.subspan(from: 0), span)
        XCTAssertEqual(span.subspan(from: 0, to: 5), span)

        XCTAssertEqual(span.subspan(from: 1), SourceSpan(lineIndex: 1, columnIndex: 3, inputIndex: 4, length: 4))
        XCTAssertEqual(span.subspan(from: 2), SourceSpan(lineIndex: 1, columnIndex: 4, inputIndex: 5, length: 3))
        XCTAssertEqual(span.subspan(from: 3), SourceSpan(lineIndex: 1, columnIndex: 5, inputIndex: 6, length: 2))
        XCTAssertEqual(span.subspan(from: 4), SourceSpan(lineIndex: 1, columnIndex: 6, inputIndex: 7, length: 1))
        // Not sure if empty spans are useful, but it probably makes sense to mirror how substrings work
        XCTAssertEqual(span.subspan(from: 5), SourceSpan(lineIndex: 1, columnIndex: 7, inputIndex: 8, length: 0))

        XCTAssertEqual(span.subspan(from: 0, to: 5), SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 5))
        XCTAssertEqual(span.subspan(from: 0, to: 4), SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 4))
        XCTAssertEqual(span.subspan(from: 0, to: 3), SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 3))
        XCTAssertEqual(span.subspan(from: 0, to: 2), SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 2))
        XCTAssertEqual(span.subspan(from: 0, to: 1), SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 1))
        XCTAssertEqual(span.subspan(from: 0, to: 0), SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 0))

        XCTAssertEqual(span.subspan(from: 1, to: 4), SourceSpan(lineIndex: 1, columnIndex: 3, inputIndex: 4, length: 3))
        XCTAssertEqual(span.subspan(from: 2, to: 3), SourceSpan(lineIndex: 1, columnIndex: 4, inputIndex: 5, length: 1))
    }
}
