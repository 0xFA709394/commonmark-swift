import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/SourceSpanTest.java
///
/// 偏差说明:Java 版对越界参数抛 IndexOutOfBoundsException 的 5 个用例,
/// Swift 版用 precondition 强制(不可捕获),故不移植;边界校验逻辑与 Java 一致。
final class SourceSpanTests: XCTestCase {

    func testSubSpan() {
        let span = SourceSpan.of(1, 2, 3, 5)

        XCTAssertEqual(span.subSpan(0), span)
        XCTAssertEqual(span.subSpan(0, 5), span)

        XCTAssertEqual(span.subSpan(1), SourceSpan.of(1, 3, 4, 4))
        XCTAssertEqual(span.subSpan(2), SourceSpan.of(1, 4, 5, 3))
        XCTAssertEqual(span.subSpan(3), SourceSpan.of(1, 5, 6, 2))
        XCTAssertEqual(span.subSpan(4), SourceSpan.of(1, 6, 7, 1))
        // Not sure if empty spans are useful, but it probably makes sense to mirror how substrings work
        XCTAssertEqual(span.subSpan(5), SourceSpan.of(1, 7, 8, 0))

        XCTAssertEqual(span.subSpan(0, 5), SourceSpan.of(1, 2, 3, 5))
        XCTAssertEqual(span.subSpan(0, 4), SourceSpan.of(1, 2, 3, 4))
        XCTAssertEqual(span.subSpan(0, 3), SourceSpan.of(1, 2, 3, 3))
        XCTAssertEqual(span.subSpan(0, 2), SourceSpan.of(1, 2, 3, 2))
        XCTAssertEqual(span.subSpan(0, 1), SourceSpan.of(1, 2, 3, 1))
        XCTAssertEqual(span.subSpan(0, 0), SourceSpan.of(1, 2, 3, 0))

        XCTAssertEqual(span.subSpan(1, 4), SourceSpan.of(1, 3, 4, 3))
        XCTAssertEqual(span.subSpan(2, 3), SourceSpan.of(1, 4, 5, 1))
    }
}
