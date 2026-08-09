import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/parser/beta/ScannerTest.java
final class ScannerTests: XCTestCase {

    func testNext() {
        let scanner = Scanner([SourceLine.of("foo bar", nil)], 0, 4)
        XCTAssertEqual(scanner.peek(), "b")
        scanner.next()
        XCTAssertEqual(scanner.peek(), "a")
        scanner.next()
        XCTAssertEqual(scanner.peek(), "r")
        scanner.next()
        XCTAssertEqual(scanner.peek(), "\0")
    }

    func testMultipleLines() {
        let scanner = Scanner([SourceLine.of("ab", nil), SourceLine.of("cde", nil)], 0, 0)
        XCTAssertTrue(scanner.hasNext())
        XCTAssertEqual(scanner.peekPreviousCodePoint(), "\0")
        XCTAssertEqual(scanner.peek(), "a")
        scanner.next()

        XCTAssertTrue(scanner.hasNext())
        XCTAssertEqual(scanner.peekPreviousCodePoint(), "a")
        XCTAssertEqual(scanner.peek(), "b")
        scanner.next()

        XCTAssertTrue(scanner.hasNext())
        XCTAssertEqual(scanner.peekPreviousCodePoint(), "b")
        XCTAssertEqual(scanner.peek(), "\n")
        scanner.next()

        XCTAssertTrue(scanner.hasNext())
        XCTAssertEqual(scanner.peekPreviousCodePoint(), "\n")
        XCTAssertEqual(scanner.peek(), "c")
        scanner.next()

        XCTAssertTrue(scanner.hasNext())
        XCTAssertEqual(scanner.peekPreviousCodePoint(), "c")
        XCTAssertEqual(scanner.peek(), "d")
        scanner.next()

        XCTAssertTrue(scanner.hasNext())
        XCTAssertEqual(scanner.peekPreviousCodePoint(), "d")
        XCTAssertEqual(scanner.peek(), "e")
        scanner.next()

        XCTAssertFalse(scanner.hasNext())
        XCTAssertEqual(scanner.peekPreviousCodePoint(), "e")
        XCTAssertEqual(scanner.peek(), "\0")
    }

    func testCodePoints() {
        // "😀" = 2 个 UTF-16 码元
        let scanner = Scanner([SourceLine.of("\u{1F60A}", nil)], 0, 0)

        XCTAssertTrue(scanner.hasNext())
        XCTAssertEqual(scanner.peekPreviousCodePoint(), "\0")
        XCTAssertEqual(scanner.peekCodePoint(), "\u{1F60A}")
        scanner.next()
        // This jumps UTF-16 code units, not code points. So jump two here
        scanner.next()

        XCTAssertFalse(scanner.hasNext())
        XCTAssertEqual(scanner.peekPreviousCodePoint(), "\u{1F60A}")
        XCTAssertEqual(scanner.peekCodePoint(), "\0")
    }

    func testTextBetween() {
        let scanner = Scanner(
            [
                SourceLine.of("ab", SourceSpan.of(10, 3, 13, 2)),
                SourceLine.of("cde", SourceSpan.of(11, 4, 20, 3)),
            ], 0, 0)

        let start = scanner.position()

        scanner.next()
        assertSourceLines(
            scanner.getSource(start, scanner.position()), "a", SourceSpan.of(10, 3, 13, 1))

        let afterA = scanner.position()

        scanner.next()
        assertSourceLines(
            scanner.getSource(start, scanner.position()), "ab", SourceSpan.of(10, 3, 13, 2))

        let afterB = scanner.position()

        scanner.next()
        assertSourceLines(
            scanner.getSource(start, scanner.position()), "ab\n", SourceSpan.of(10, 3, 13, 2))

        scanner.next()
        assertSourceLines(
            scanner.getSource(start, scanner.position()),
            "ab\nc",
            SourceSpan.of(10, 3, 13, 2),
            SourceSpan.of(11, 4, 20, 1))

        scanner.next()
        assertSourceLines(
            scanner.getSource(start, scanner.position()),
            "ab\ncd",
            SourceSpan.of(10, 3, 13, 2),
            SourceSpan.of(11, 4, 20, 2))

        scanner.next()
        assertSourceLines(
            scanner.getSource(start, scanner.position()),
            "ab\ncde",
            SourceSpan.of(10, 3, 13, 2),
            SourceSpan.of(11, 4, 20, 3))

        assertSourceLines(
            scanner.getSource(afterA, scanner.position()),
            "b\ncde",
            SourceSpan.of(10, 4, 14, 1),
            SourceSpan.of(11, 4, 20, 3))

        assertSourceLines(
            scanner.getSource(afterB, scanner.position()),
            "\ncde",
            SourceSpan.of(11, 4, 20, 3))
    }

    private func assertSourceLines(
        _ sourceLines: SourceLines, _ expectedContent: String, _ expectedSourceSpans: SourceSpan...
    ) {
        XCTAssertEqual(sourceLines.getContent(), expectedContent)
        XCTAssertEqual(sourceLines.getSourceSpans(), expectedSourceSpans)
    }

    func testNextString() {
        let scanner = Scanner.of(
            SourceLines.of([SourceLine.of("hey ya", nil), SourceLine.of("hi", nil)]))
        XCTAssertFalse(scanner.next("hoy"))
        XCTAssertTrue(scanner.next("hey"))
        XCTAssertTrue(scanner.next(" "))
        XCTAssertFalse(scanner.next("yo"))
        XCTAssertTrue(scanner.next("ya"))
        XCTAssertFalse(scanner.next(" "))
    }
}
