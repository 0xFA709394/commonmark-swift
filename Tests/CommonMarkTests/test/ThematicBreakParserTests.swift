import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/ThematicBreakParserTest.java
final class ThematicBreakParserTests: XCTestCase {

    private static let parser = Parser.builder().build()

    func testLiteral() {
        assertLiteral("***", "***")
        assertLiteral("-- -", "-- -")
        assertLiteral("  __  __  __  ", "  __  __  __  ")
        assertLiteral("***", "> ***")
    }

    private func assertLiteral(_ expected: String, _ input: String) {
        let tb: ThematicBreak = Nodes.find(Self.parser.parse(input), ThematicBreak.self)
        XCTAssertEqual(tb.literal, expected)
    }
}
