import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/LinkReferenceDefinitionNodeTest.java
final class LinkReferenceDefinitionNodeTests: XCTestCase {

    func testDefinitionWithoutParagraph() {
        let document = parse("This is a paragraph with a [foo] link.\n\n[foo]: /url 'title'")
        let nodes = Nodes.getChildren(document)

        XCTAssertEqual(nodes.count, 2)
        XCTAssertTrue(nodes[0] is Paragraph)
        let definition = assertDef(nodes[1], "foo")

        XCTAssertEqual(definition.destination, "/url")
        XCTAssertEqual(definition.title, "title")
    }

    func testDefinitionWithParagraph() {
        let document = parse("[foo]: /url\nThis is a paragraph with a [foo] link.")
        let nodes = Nodes.getChildren(document)

        XCTAssertEqual(nodes.count, 2)
        // Note that definition is not part of the paragraph, it's a sibling
        XCTAssertTrue(nodes[0] is LinkReferenceDefinition)
        XCTAssertTrue(nodes[1] is Paragraph)
    }

    func testMultipleDefinitions() {
        let document = parse("This is a paragraph with a [foo] link.\n\n[foo]: /url\n[bar]: /url")
        let nodes = Nodes.getChildren(document)

        XCTAssertEqual(nodes.count, 3)
        XCTAssertTrue(nodes[0] is Paragraph)
        assertDef(nodes[1], "foo")
        assertDef(nodes[2], "bar")
    }

    func testMultipleDefinitionsWithSameLabel() {
        let document =
            parse("This is a paragraph with a [foo] link.\n\n[foo]: /url1\n[foo]: /url2")
        let nodes = Nodes.getChildren(document)

        XCTAssertEqual(nodes.count, 3)
        XCTAssertTrue(nodes[0] is Paragraph)
        let def1 = assertDef(nodes[1], "foo")
        XCTAssertEqual(def1.destination, "/url1")
        // When there's multiple definitions with the same label, the first one "wins", as in
        // reference links will use that. But we still want to preserve the original definitions
        // in the document.
        let def2 = assertDef(nodes[2], "foo")
        XCTAssertEqual(def2.destination, "/url2")
    }

    func testDefinitionOfReplacedBlock() {
        let document = parse("[foo]: /url\nHeading\n=======")
        let nodes = Nodes.getChildren(document)

        XCTAssertEqual(nodes.count, 2)
        assertDef(nodes[0], "foo")
        XCTAssertTrue(nodes[1] is Heading)
    }

    func testDefinitionInListItem() {
        let document = parse("* [foo]: /url\n  [foo]\n")
        XCTAssertTrue(document.firstChild is BulletList)
        let item = document.firstChild!.firstChild!
        XCTAssertTrue(item is ListItem)

        let nodes = Nodes.getChildren(item)
        XCTAssertEqual(nodes.count, 2)
        assertDef(nodes[0], "foo")
        XCTAssertTrue(nodes[1] is Paragraph)
    }

    func testDefinitionInListItem2() {
        let document = parse("* [foo]: /url\n* [foo]\n")
        XCTAssertTrue(document.firstChild is BulletList)

        let items = Nodes.getChildren(document.firstChild!)
        XCTAssertEqual(items.count, 2)
        let item1 = items[0]
        let item2 = items[1]

        XCTAssertTrue(item1 is ListItem)
        XCTAssertTrue(item2 is ListItem)

        XCTAssertEqual(Nodes.getChildren(item1).count, 1)
        assertDef(item1.firstChild!, "foo")

        XCTAssertEqual(Nodes.getChildren(item2).count, 1)
        XCTAssertTrue(item2.firstChild is Paragraph)
    }

    func testDefinitionLabelCaseIsPreserved() {
        let document = parse("This is a paragraph with a [foo] link.\n\n[fOo]: /url 'title'")
        let nodes = Nodes.getChildren(document)

        XCTAssertEqual(nodes.count, 2)
        XCTAssertTrue(nodes[0] is Paragraph)
        assertDef(nodes[1], "fOo")
    }

    private func parse(_ input: String) -> Node {
        Parser.builder().build().parse(input)
    }

    @discardableResult
    private func assertDef(_ node: Node, _ label: String) -> LinkReferenceDefinition {
        XCTAssertTrue(node is LinkReferenceDefinition)
        let def = node as! LinkReferenceDefinition
        XCTAssertEqual(def.label, label)
        return def
    }
}
