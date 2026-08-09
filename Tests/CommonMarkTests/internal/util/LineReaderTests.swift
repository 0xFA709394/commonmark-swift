import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/internal/util/LineReaderTest.java
///
/// 偏差说明:Java 版基于 Reader 流式读取,测试用 SlowStringReader 验证缓冲区边界行为;
/// Swift 版输入为完整 String,无缓冲区边界,但所有可见行为(行内容/行终止符序列)保持一致,
/// 原缓冲区边界用例(CHAR_BUFFER_SIZE±n)仍作为行为用例保留。
final class LineReaderTests: XCTestCase {

    func testReadLine() {
        assertLines()

        assertLines("", "\n")
        assertLines("foo", "\n", "bar", "\n")
        assertLines("foo", "\n", "bar", nil)
        assertLines("", "\n", "", "\n")
        assertLines(repeatString("a", LineReader.charBufferSize - 1), "\n")
        assertLines(repeatString("a", LineReader.charBufferSize), "\n")
        assertLines(repeatString("a", LineReader.charBufferSize) + "b", "\n")

        assertLines("", "\r\n")
        assertLines("foo", "\r\n", "bar", "\r\n")
        assertLines("foo", "\r\n", "bar", nil)
        assertLines("", "\r\n", "", "\r\n")
        assertLines(repeatString("a", LineReader.charBufferSize - 2), "\r\n")
        assertLines(repeatString("a", LineReader.charBufferSize - 1), "\r\n")
        assertLines(repeatString("a", LineReader.charBufferSize), "\r\n")
        assertLines(repeatString("a", LineReader.charBufferSize) + "b", "\r\n")

        assertLines("", "\r")
        assertLines("foo", "\r", "bar", "\r")
        assertLines("foo", "\r", "bar", nil)
        assertLines("", "\r", "", "\r")
        assertLines(repeatString("a", LineReader.charBufferSize - 1), "\r")
        assertLines(repeatString("a", LineReader.charBufferSize), "\r")
        assertLines(repeatString("a", LineReader.charBufferSize) + "b", "\r")

        assertLines("", "\n", "", "\r", "", "\r\n", "", "\n")
        assertLines(
            "what", "\r", "are", "\r", "", "\r", "you", "\r\n", "", "\r\n", "even", "\n",
            "doing", nil)
    }

    func testClose() {
        // Java 版验证 close 后 reader 抛 IOException;Swift 版无底层 Reader,仅验证幂等不崩。
        let lineReader = LineReader("test")
        lineReader.close()
        lineReader.close()
    }

    private func assertLines(_ s: String?...) {
        XCTAssertTrue(s.count % 2 == 0, "Expected parts needs to be even (pairs of content and terminator)")
        let input = s.compactMap { $0 }.joined()

        let lineReader = LineReader(input)
        var lines: [String?] = []
        while let line = lineReader.readLine() {
            lines.append(line)
            lines.append(lineReader.lineTerminator)
        }
        XCTAssertNil(lineReader.lineTerminator)
        XCTAssertEqual(lines, s)
    }

    private func repeatString(_ s: String, _ count: Int) -> String {
        String(repeating: s, count: count)
    }
}
