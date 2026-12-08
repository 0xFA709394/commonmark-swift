import XCTest
import CommonMark
import CommonMarkTestUtil

final class TestNodesTests: XCTestCase {

    private func makeDocument() -> (document: Document, paragraph: Paragraph, text: Text) {
        let document = Document()
        let paragraph = Paragraph()
        let text = Text("text")
        paragraph.appendChild(text)
        document.appendChild(paragraph)
        return (document, paragraph, text)
    }

    func testSwiftStyleLookup() {
        let (document, paragraph, text) = makeDocument()

        let children = TestNodes.children(of: document)
        XCTAssertEqual(children.count, 1)
        XCTAssertTrue(children[0] === paragraph)
        XCTAssertTrue(TestNodes.first(Text.self, in: document) === text)
        XCTAssertNil(TestNodes.first(Heading.self, in: document))
        XCTAssertTrue(TestNodes.find(Text.self, in: document) === text)
    }

    func testLegacyLookup() {
        let (document, paragraph, text) = makeDocument()

        let children = TestNodes.getChildren(document)
        XCTAssertEqual(children.count, 1)
        XCTAssertTrue(children[0] === paragraph)
        XCTAssertTrue(TestNodes.tryFind(document, Text.self) === text)
        XCTAssertTrue(TestNodes.find(document, Text.self) === text)
    }
}
