import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/parser/beta/ScannerTest.java
final class ScannerTests: XCTestCase {

    func testNext() {
        let scanner = Scanner([SourceLine(content: "foo bar", span: nil)], 0, 4)
        XCTAssertEqual(scanner.peek(), "b")
        scanner.next()
        XCTAssertEqual(scanner.peek(), "a")
        scanner.next()
        XCTAssertEqual(scanner.peek(), "r")
        scanner.next()
        XCTAssertEqual(scanner.peek(), "\0")
    }

    func testMultipleLines() {
        let scanner = Scanner([SourceLine(content: "ab", span: nil), SourceLine(content: "cde", span: nil)], 0, 0)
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
        let scanner = Scanner([SourceLine(content: "\u{1F60A}", span: nil)], 0, 0)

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
                SourceLine(content: "ab", span: SourceSpan(lineIndex: 10, columnIndex: 3, inputIndex: 13, length: 2)),
                SourceLine(content: "cde", span: SourceSpan(lineIndex: 11, columnIndex: 4, inputIndex: 20, length: 3)),
            ], 0, 0)

        let start = scanner.position()

        scanner.next()
        assertSourceLines(
            scanner.getSource(start, scanner.position()), "a", SourceSpan(lineIndex: 10, columnIndex: 3, inputIndex: 13, length: 1))

        let afterA = scanner.position()

        scanner.next()
        assertSourceLines(
            scanner.getSource(start, scanner.position()), "ab", SourceSpan(lineIndex: 10, columnIndex: 3, inputIndex: 13, length: 2))

        let afterB = scanner.position()

        scanner.next()
        assertSourceLines(
            scanner.getSource(start, scanner.position()), "ab\n", SourceSpan(lineIndex: 10, columnIndex: 3, inputIndex: 13, length: 2))

        scanner.next()
        assertSourceLines(
            scanner.getSource(start, scanner.position()),
            "ab\nc",
            SourceSpan(lineIndex: 10, columnIndex: 3, inputIndex: 13, length: 2),
            SourceSpan(lineIndex: 11, columnIndex: 4, inputIndex: 20, length: 1))

        scanner.next()
        assertSourceLines(
            scanner.getSource(start, scanner.position()),
            "ab\ncd",
            SourceSpan(lineIndex: 10, columnIndex: 3, inputIndex: 13, length: 2),
            SourceSpan(lineIndex: 11, columnIndex: 4, inputIndex: 20, length: 2))

        scanner.next()
        assertSourceLines(
            scanner.getSource(start, scanner.position()),
            "ab\ncde",
            SourceSpan(lineIndex: 10, columnIndex: 3, inputIndex: 13, length: 2),
            SourceSpan(lineIndex: 11, columnIndex: 4, inputIndex: 20, length: 3))

        assertSourceLines(
            scanner.getSource(afterA, scanner.position()),
            "b\ncde",
            SourceSpan(lineIndex: 10, columnIndex: 4, inputIndex: 14, length: 1),
            SourceSpan(lineIndex: 11, columnIndex: 4, inputIndex: 20, length: 3))

        assertSourceLines(
            scanner.getSource(afterB, scanner.position()),
            "\ncde",
            SourceSpan(lineIndex: 11, columnIndex: 4, inputIndex: 20, length: 3))
    }

    private func assertSourceLines(
        _ sourceLines: SourceLines, _ expectedContent: String, _ expectedSourceSpans: SourceSpan...
    ) {
        XCTAssertEqual(sourceLines.content, expectedContent)
        XCTAssertEqual(sourceLines.sourceSpans, expectedSourceSpans)
    }

    func testNextString() {
        let scanner = Scanner(
            lines: SourceLines([SourceLine(content: "hey ya", span: nil), SourceLine(content: "hi", span: nil)]))
        XCTAssertFalse(scanner.next("hoy"))
        XCTAssertTrue(scanner.next("hey"))
        XCTAssertTrue(scanner.next(" "))
        XCTAssertFalse(scanner.next("yo"))
        XCTAssertTrue(scanner.next("ya"))
        XCTAssertFalse(scanner.next(" "))
    }
}
