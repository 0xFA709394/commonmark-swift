import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/internal/LinkReferenceDefinitionParserTest.java
final class LinkReferenceDefinitionParserTests: XCTestCase {

    private let parser = LinkReferenceDefinitionParser()

    func testStartLabel() {
        assertState("[", .label, "[")
    }

    func testStartNoLabel() {
        // Not a label
        assertParagraph("a")
        // Can not go back to parsing link reference definitions
        parse("a")
        parse("[")
        XCTAssertEqual(parser.state, .paragraph)
        assertParagraphLines("a\n[", parser)
    }

    func testEmptyLabel() {
        assertParagraph("[]: /")
        assertParagraph("[ ]: /")
        assertParagraph("[ \t\n\u{B}\u{C}\r ]: /")
    }

    func testLabelColon() {
        assertParagraph("[foo] : /")
    }

    func testLabel() {
        assertState("[foo]:", .destination, "[foo]:")
        assertState("[ foo ]:", .destination, "[ foo ]:")
    }

    func testLabelInvalid() {
        assertParagraph("[foo[]:")
    }

    func testLabelMultiline() {
        parse("[two")
        XCTAssertEqual(parser.state, .label)
        parse("lines]:")
        XCTAssertEqual(parser.state, .destination)
        parse("/url")
        XCTAssertEqual(parser.state, .startTitle)
        assertDef(parser.getDefinitions()[0], "two\nlines", "/url", nil)
    }

    func testLabelStartsWithNewline() {
        parse("[")
        XCTAssertEqual(parser.state, .label)
        parse("weird]:")
        XCTAssertEqual(parser.state, .destination)
        parse("/url")
        XCTAssertEqual(parser.state, .startTitle)
        assertDef(parser.getDefinitions()[0], "\nweird", "/url", nil)
    }

    func testDestination() {
        parse("[foo]: /url")
        XCTAssertEqual(parser.state, .startTitle)
        assertParagraphLines("", parser)

        XCTAssertEqual(parser.getDefinitions().count, 1)
        assertDef(parser.getDefinitions()[0], "foo", "/url", nil)

        parse("[bar]: </url2>")
        assertDef(parser.getDefinitions()[1], "bar", "/url2", nil)
    }

    func testDestinationInvalid() {
        assertParagraph("[foo]: <bar<>")
    }

    func testTitle() {
        parse("[foo]: /url 'title'")
        XCTAssertEqual(parser.state, .startDefinition)
        assertParagraphLines("", parser)

        XCTAssertEqual(parser.getDefinitions().count, 1)
        assertDef(parser.getDefinitions()[0], "foo", "/url", "title")
    }

    func testTitleStartWhitespace() {
        parse("[foo]: /url")
        XCTAssertEqual(parser.state, .startTitle)
        assertParagraphLines("", parser)

        parse("   ")

        XCTAssertEqual(parser.state, .startDefinition)
        assertParagraphLines("   ", parser)

        XCTAssertEqual(parser.getDefinitions().count, 1)
        assertDef(parser.getDefinitions()[0], "foo", "/url", nil)
    }

    func testTitleMultiline() {
        parse("[foo]: /url 'two")
        XCTAssertEqual(parser.state, .title)
        assertParagraphLines("[foo]: /url 'two", parser)
        XCTAssertTrue(parser.getDefinitions().isEmpty)

        parse("lines")
        XCTAssertEqual(parser.state, .title)
        assertParagraphLines("[foo]: /url 'two\nlines", parser)
        XCTAssertTrue(parser.getDefinitions().isEmpty)

        parse("'")
        XCTAssertEqual(parser.state, .startDefinition)
        assertParagraphLines("", parser)

        XCTAssertEqual(parser.getDefinitions().count, 1)
        assertDef(parser.getDefinitions()[0], "foo", "/url", "two\nlines\n")
    }

    func testTitleMultiline2() {
        parse("[foo]: /url '")
        XCTAssertEqual(parser.state, .title)
        parse("title'")
        XCTAssertEqual(parser.state, .startDefinition)

        assertDef(parser.getDefinitions()[0], "foo", "/url", "\ntitle")
    }

    func testTitleMultiline3() {
        parse("[foo]: /url")
        XCTAssertEqual(parser.state, .startTitle)
        // Note that this looks like a valid title until we parse "bad", at which point we need to
        // treat the whole line as a paragraph line and discard any already parsed title.
        parse("\"title\" bad")
        XCTAssertEqual(parser.state, .paragraph)

        assertDef(parser.getDefinitions()[0], "foo", "/url", nil)
    }

    func testTitleMultiline4() {
        parse("[foo]: /url")
        XCTAssertEqual(parser.state, .startTitle)
        parse("(title")
        XCTAssertEqual(parser.state, .title)
        parse("foo(")
        XCTAssertEqual(parser.state, .paragraph)

        assertDef(parser.getDefinitions()[0], "foo", "/url", nil)
    }

    func testTitleInvalid() {
        assertParagraph("[foo]: /url (invalid(")
        assertParagraph("[foo]: </url>'title'")
        assertParagraph("[foo]: /url 'title' INVALID")
    }

    private func parse(_ content: String) {
        parser.parse(SourceLine(content: content, span: nil))
    }

    private func assertParagraph(_ input: String) {
        assertState(input, .paragraph, input)
    }

    private func assertState(
        _ input: String, _ state: LinkReferenceDefinitionParser.State, _ paragraphContent: String
    ) {
        let parser = LinkReferenceDefinitionParser()
        parser.parse(SourceLine(content: input, span: nil))
        XCTAssertEqual(parser.state, state)
        assertParagraphLines(paragraphContent, parser)
    }

    private func assertDef(
        _ def: LinkReferenceDefinition, _ label: String, _ destination: String, _ title: String?
    ) {
        XCTAssertEqual(def.label, label)
        XCTAssertEqual(def.destination, destination)
        XCTAssertEqual(def.title, title)
    }

    private func assertParagraphLines(_ expectedContent: String, _ parser: LinkReferenceDefinitionParser) {
        let actual = parser.getParagraphLines().content
        XCTAssertEqual(actual, expectedContent)
    }
}
