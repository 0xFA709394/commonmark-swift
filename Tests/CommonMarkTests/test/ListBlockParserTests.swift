import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/ListBlockParserTest.java
final class ListBlockParserTests: XCTestCase {

    private static let parser = Parser.builder().build()

    func testBulletListIndents() {
        assertListItemIndents("* foo", 0, 2)
        assertListItemIndents(" * foo", 1, 3)
        assertListItemIndents("  * foo", 2, 4)
        assertListItemIndents("   * foo", 3, 5)

        assertListItemIndents("*  foo", 0, 3)
        assertListItemIndents("*   foo", 0, 4)
        assertListItemIndents("*    foo", 0, 5)
        assertListItemIndents(" *  foo", 1, 4)
        assertListItemIndents("   *    foo", 3, 8)

        // The indent is relative to any containing blocks
        assertListItemIndents("> * foo", 0, 2)
        assertListItemIndents(">  * foo", 1, 3)
        assertListItemIndents(">  *  foo", 1, 4)

        // Tab counts as 3 spaces here (to the next tab stop column of 4) -> content indent is 1+3
        assertListItemIndents("*\tfoo", 0, 4)

        // Empty list, content indent is expected to be 2
        assertListItemIndents("-\n", 0, 2)
    }

    func testOrderedListIndents() {
        assertListItemIndents("1. foo", 0, 3)
        assertListItemIndents(" 1. foo", 1, 4)
        assertListItemIndents("  1. foo", 2, 5)
        assertListItemIndents("   1. foo", 3, 6)

        assertListItemIndents("1.  foo", 0, 4)
        assertListItemIndents("1.   foo", 0, 5)
        assertListItemIndents("1.    foo", 0, 6)
        assertListItemIndents(" 1.  foo", 1, 5)
        assertListItemIndents("  1.    foo", 2, 8)

        assertListItemIndents("> 1. foo", 0, 3)
        assertListItemIndents(">  1. foo", 1, 4)
        assertListItemIndents(">  1.  foo", 1, 5)

        assertListItemIndents("1.\tfoo", 0, 4)
    }

    private func assertListItemIndents(
        _ input: String, _ expectedMarkerIndent: Int, _ expectedContentIndent: Int
    ) {
        let doc = Self.parser.parse(input)
        let listItem: ListItem = Nodes.find(doc, ListItem.self)
        XCTAssertEqual(listItem.markerIndent, expectedMarkerIndent)
        XCTAssertEqual(listItem.contentIndent, expectedContentIndent)
    }
}
