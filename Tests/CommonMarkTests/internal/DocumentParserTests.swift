import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/internal/DocumentParserTest.java
final class DocumentParserTests: XCTestCase {

    private static let coreFactories: [(String, any BlockParserFactory)] = [
        ("BlockQuoteParser.Factory", BlockQuoteParser.Factory()),
        ("HeadingParser.Factory", HeadingParser.Factory()),
        ("FencedCodeBlockParser.Factory", FencedCodeBlockParser.Factory()),
        ("HtmlBlockParser.Factory", HtmlBlockParser.Factory()),
        ("ThematicBreakParser.Factory", ThematicBreakParser.Factory()),
        ("ListBlockParser.Factory", ListBlockParser.Factory()),
        ("IndentedCodeBlockParser.Factory", IndentedCodeBlockParser.Factory()),
    ]

    func testCalculateBlockParserFactories_givenAFullListOfAllowedNodes_includesAllCoreFactories() {
        let customParserFactories: [any BlockParserFactory] = []
        let enabledBlockTypes: [Block.Type] = [
            BlockQuote.self,
            Heading.self,
            FencedCodeBlock.self,
            HtmlBlock.self,
            ThematicBreak.self,
            ListBlock.self,
            IndentedCodeBlock.self,
        ]

        let blockParserFactories =
            DocumentParser.calculateBlockParserFactories(customParserFactories, enabledBlockTypes)
        XCTAssertEqual(blockParserFactories.count, DocumentParserTests.coreFactories.count)

        for (name, factory) in DocumentParserTests.coreFactories {
            XCTAssertTrue(
                hasInstance(blockParserFactories, type(of: factory)),
                "Missing factory: \(name)")
        }
    }

    func testCalculateBlockParserFactories_givenAListOfAllowedNodes_includesAssociatedFactories() {
        let customParserFactories: [any BlockParserFactory] = []
        let nodes: [Block.Type] = [IndentedCodeBlock.self]

        let blockParserFactories =
            DocumentParser.calculateBlockParserFactories(customParserFactories, nodes)

        XCTAssertEqual(blockParserFactories.count, 1)
        XCTAssertTrue(hasInstance(blockParserFactories, IndentedCodeBlockParser.Factory.self))
    }

    private func hasInstance(
        _ blockParserFactories: [any BlockParserFactory],
        _ factoryClass: Any.Type
    ) -> Bool {
        for factory in blockParserFactories {
            if type(of: factory) == factoryClass {
                return true
            }
        }
        return false
    }
}
