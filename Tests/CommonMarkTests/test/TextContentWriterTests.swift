import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/TextContentWriterTest.java
final class TextContentWriterTests: XCTestCase {

    func testWhitespace() {
        let buffer = TextContentWriter.Buffer()
        let writer = TextContentWriter(buffer)
        writer.write("foo")
        writer.whitespace()
        writer.write("bar")
        XCTAssertEqual(buffer.value, "foo bar")
    }

    func testColon() {
        let buffer = TextContentWriter.Buffer()
        let writer = TextContentWriter(buffer)
        writer.write("foo")
        writer.colon()
        writer.write("bar")
        XCTAssertEqual(buffer.value, "foo:bar")
    }

    func testLine() {
        let buffer = TextContentWriter.Buffer()
        let writer = TextContentWriter(buffer)
        writer.write("foo")
        writer.line()
        writer.write("bar")
        XCTAssertEqual(buffer.value, "foo\nbar")
    }

    func testWriteStripped() {
        let buffer = TextContentWriter.Buffer()
        let writer = TextContentWriter(buffer)
        writer.writeStripped("foo\n bar")
        XCTAssertEqual(buffer.value, "foo bar")
    }

    func testWrite() {
        let buffer = TextContentWriter.Buffer()
        let writer = TextContentWriter(buffer)
        writer.writeStripped("foo bar")
        XCTAssertEqual(buffer.value, "foo bar")
    }
}
