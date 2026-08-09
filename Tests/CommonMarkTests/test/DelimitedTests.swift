import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/DelimitedTest.java
final class DelimitedTests: XCTestCase {

    func testEmphasisDelimiters() {
        let input = "* *emphasis* \n* **strong** \n* _important_ \n* __CRITICAL__ \n"

        let parser = Parser.builder().build()
        let document = parser.parse(input)

        final class CollectVisitor: AbstractVisitor {
            var list: [any Delimited] = []
            override func visit(_ node: Emphasis) { list.append(node) }
            override func visit(_ node: StrongEmphasis) { list.append(node) }
        }
        let visitor = CollectVisitor()
        document.accept(visitor)
        let list = visitor.list

        XCTAssertEqual(list.count, 4)

        let emphasis = list[0]
        let strong = list[1]
        let important = list[2]
        let critical = list[3]

        XCTAssertEqual(emphasis.openingDelimiter, "*")
        XCTAssertEqual(emphasis.closingDelimiter, "*")
        XCTAssertEqual(strong.openingDelimiter, "**")
        XCTAssertEqual(strong.closingDelimiter, "**")
        XCTAssertEqual(important.openingDelimiter, "_")
        XCTAssertEqual(important.closingDelimiter, "_")
        XCTAssertEqual(critical.openingDelimiter, "__")
        XCTAssertEqual(critical.closingDelimiter, "__")
    }
}
