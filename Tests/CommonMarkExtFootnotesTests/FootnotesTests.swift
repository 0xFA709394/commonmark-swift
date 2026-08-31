import XCTest
import CommonMark
import CommonMarkExtFootnotes

/// 移植自 commonmark-ext-footnotes/src/test/java/org/commonmark/ext/footnotes/FootnotesTest.java
final class FootnotesTests: XCTestCase {

    private static let extensions: [any Extension] = [FootnotesExtension()]
    private static let parser = Parser { $0.extensions = extensions }

    func testDefBlockStart() {
        for s in ["1", "a", "^", "*", "\\a", "\u{1F642}", "&0"] {
            let doc = Self.parser.parse("[^\(s)]: footnote\n")
            let def: FootnoteDefinition = find(doc, FootnoteDefinition.self)
            XCTAssertEqual(def.label, s)
        }

        for s in ["", " ", "a b", "]", "\r", "\n", "\t"] {
            let input = "[^\(s)]: footnote\n"
            let doc = Self.parser.parse(input)
            XCTAssertNil(tryFind(doc, FootnoteDefinition.self) as FootnoteDefinition?, "input: \(input.debugDescription)")
        }
    }

    func testDefBlockStartInterrupts() {
        // This is different from a link reference definition, which can only be at the start of
        // paragraphs.
        let doc = Self.parser.parse("test\n[^1]: footnote\n")
        let paragraph: Paragraph = find(doc, Paragraph.self)
        let def: FootnoteDefinition = find(doc, FootnoteDefinition.self)
        XCTAssertEqual((paragraph.lastChild as! Text).literal, "test")
        XCTAssertEqual(def.label, "1")
    }

    func testDefBlockStartIndented() {
        let doc1 = Self.parser.parse("   [^1]: footnote\n")
        XCTAssertEqual(find(doc1, FootnoteDefinition.self).label, "1")
        let doc2 = Self.parser.parse("    [^1]: footnote\n")
        assertNone(doc2, FootnoteDefinition.self)
    }

    func testDefMultiple() {
        let doc = Self.parser.parse("[^1]: foo\n[^2]: bar\n")
        let defs = findAll(doc, FootnoteDefinition.self)
        XCTAssertEqual(defs[0].label, "1")
        XCTAssertEqual(defs[1].label, "2")
    }

    func testDefBlockStartAfterLinkReferenceDefinition() {
        let doc = Self.parser.parse("[foo]: /url\n[^1]: footnote\n")
        let linkReferenceDef: LinkReferenceDefinition = find(doc, LinkReferenceDefinition.self)
        let footnotesDef: FootnoteDefinition = find(doc, FootnoteDefinition.self)
        XCTAssertEqual(linkReferenceDef.label, "foo")
        XCTAssertEqual(footnotesDef.label, "1")
    }

    func testDefContainsParagraph() {
        let doc = Self.parser.parse("[^1]: footnote\n")
        let def: FootnoteDefinition = find(doc, FootnoteDefinition.self)
        let paragraph = def.firstChild as! Paragraph
        assertText("footnote", paragraph.firstChild!)
    }

    func testDefBlockStartSpacesAfterColon() {
        let doc = Self.parser.parse("[^1]:        footnote\n")
        let def: FootnoteDefinition = find(doc, FootnoteDefinition.self)
        let paragraph = def.firstChild as! Paragraph
        assertText("footnote", paragraph.firstChild!)
    }

    func testDefContainsIndentedCodeBlock() {
        let doc = Self.parser.parse("[^1]:\n        code\n")
        let def: FootnoteDefinition = find(doc, FootnoteDefinition.self)
        let codeBlock = def.firstChild as! IndentedCodeBlock
        XCTAssertEqual(codeBlock.literal, "code\n")
    }

    func testDefContainsMultipleLines() {
        let doc = Self.parser.parse("[^1]: footnote\nstill\n")
        let def: FootnoteDefinition = find(doc, FootnoteDefinition.self)
        XCTAssertEqual(def.label, "1")
        let paragraph = def.firstChild as! Paragraph
        assertText("footnote", paragraph.firstChild!)
        assertText("still", paragraph.lastChild!)
    }

    func testDefContainsMultipleParagraphs() {
        let doc = Self.parser.parse("[^1]: footnote p1\n\n    footnote p2\n")
        let def: FootnoteDefinition = find(doc, FootnoteDefinition.self)
        XCTAssertEqual(def.label, "1")
        let p1 = def.firstChild as! Paragraph
        assertText("footnote p1", p1.firstChild!)
        let p2 = p1.next as! Paragraph
        assertText("footnote p2", p2.firstChild!)
    }

    func testDefFollowedByParagraph() {
        let doc = Self.parser.parse("[^1]: footnote\n\nnormal paragraph\n")
        let def: FootnoteDefinition = find(doc, FootnoteDefinition.self)
        XCTAssertEqual(def.label, "1")
        assertText("footnote", def.firstChild!.firstChild!)
        assertText("normal paragraph", def.next!.firstChild!)
    }

    func testDefContainsList() {
        let doc = Self.parser.parse("[^1]: - foo\n    - bar\n")
        let def: FootnoteDefinition = find(doc, FootnoteDefinition.self)
        XCTAssertEqual(def.label, "1")
        let list = def.firstChild as! BulletList
        let item1 = list.firstChild as! ListItem
        let item2 = list.lastChild as! ListItem
        assertText("foo", item1.firstChild!.firstChild!)
        assertText("bar", item2.firstChild!.firstChild!)
    }

    func testDefInterruptedByOthers() {
        let doc = Self.parser.parse("[^1]: footnote\n# Heading\n")
        let def: FootnoteDefinition = find(doc, FootnoteDefinition.self)
        let heading: Heading = find(doc, Heading.self)
        XCTAssertEqual(def.label, "1")
        assertText("Heading", heading.firstChild!)
    }

    func testReference() {
        let doc = Self.parser.parse("Test [^foo]\n\n[^foo]: /url\n")
        let ref: FootnoteReference = find(doc, FootnoteReference.self)
        XCTAssertEqual(ref.label, "foo")
    }

    func testReferenceNoDefinition() {
        let doc = Self.parser.parse("Test [^foo]\n")
        assertNone(doc, FootnoteReference.self)
    }

    func testRefWithEmphasisInside() {
        // No emphasis inside footnote reference, should just be treated as text
        let doc = Self.parser.parse("Test [^*foo*]\n\n[^*foo*]: def\n")
        let ref: FootnoteReference = find(doc, FootnoteReference.self)
        XCTAssertEqual(ref.label, "*foo*")
        XCTAssertNil(ref.firstChild)
        let paragraph = doc.firstChild!
        let text = paragraph.firstChild as! Text
        XCTAssertEqual(text.literal, "Test ")
        XCTAssertTrue(text.next === ref)
        XCTAssertTrue(paragraph.lastChild === ref)
    }

    func testRefWithEmphasisAround() {
        // Emphasis around footnote reference, the * inside needs to be removed from emphasis
        // processing
        let doc = Self.parser.parse("Test *abc [^foo*] def*\n\n[^foo*]: def\n")
        let ref: FootnoteReference = find(doc, FootnoteReference.self)
        XCTAssertEqual(ref.label, "foo*")
        assertText("abc ", ref.previous!)
        assertText(" def", ref.next!)
        let em: Emphasis = find(doc, Emphasis.self)
        XCTAssertTrue(ref.parent === em)
    }

    func testRefAfterBang() {
        let doc = Self.parser.parse("Test![^foo]\n\n[^foo]: def\n")
        let ref: FootnoteReference = find(doc, FootnoteReference.self)
        XCTAssertEqual(ref.label, "foo")
        let paragraph = doc.firstChild!
        assertText("Test!", paragraph.firstChild!)
    }

    func testRefAsLabelOnly() {
        // [^bar] is a footnote but [foo] is just text, because full reference links (text `foo`,
        // label `^bar`) don't resolve as footnotes. If `[foo][^bar]` fails to parse as a
        // bracket, `[^bar]` by itself needs to be tried.
        let doc = Self.parser.parse("Test [foo][^bar]\n\n[^bar]: footnote\n")
        let ref: FootnoteReference = find(doc, FootnoteReference.self)
        XCTAssertEqual(ref.label, "bar")
        let paragraph = doc.firstChild!
        assertText("Test [foo]", paragraph.firstChild!)
    }

    func testRefWithEmptyLabel() {
        // [^bar] is a footnote but [] is just text, because collapsed reference links don't
        // resolve as footnotes
        let doc = Self.parser.parse("Test [^bar][]\n\n[^bar]: footnote\n")
        let ref: FootnoteReference = find(doc, FootnoteReference.self)
        XCTAssertEqual(ref.label, "bar")
        let paragraph = doc.firstChild!
        assertText("Test ", paragraph.firstChild!)
        assertText("[]", paragraph.lastChild!)
    }

    func testRefWithBracket() {
        // Not a footnote, [ needs to be escaped
        let doc = Self.parser.parse("Test [^f[oo]\n\n[^f[oo]: /url\n")
        assertNone(doc, FootnoteReference.self)
    }

    func testRefWithBackslash() {
        let doc = Self.parser.parse("[^\\foo]\n\n[^\\foo]: note\n")
        let ref: FootnoteReference = find(doc, FootnoteReference.self)
        XCTAssertEqual(ref.label, "\\foo")
        let def: FootnoteDefinition = find(doc, FootnoteDefinition.self)
        XCTAssertEqual(def.label, "\\foo")
    }

    func testPreferInlineLink() {
        let doc = Self.parser.parse("Test [^bar](/url)\n\n[^bar]: footnote\n")
        assertNone(doc, FootnoteReference.self)
    }

    func testPreferReferenceLink() {
        // This is tricky because `[^*foo*][foo]` is a valid link already. If `[foo]` was not
        // defined, the first bracket would be a footnote.
        let doc = Self.parser.parse("Test [^*foo*][foo]\n\n[^*foo*]: /url\n\n[foo]: /url")
        assertNone(doc, FootnoteReference.self)
    }

    func testReferenceLinkWithoutDefinition() {
        // Similar to previous test but there's no definition
        let doc = Self.parser.parse("Test [^*foo*][foo]\n\n[^*foo*]: def\n")
        let ref: FootnoteReference = find(doc, FootnoteReference.self)
        XCTAssertEqual(ref.label, "*foo*")
        let paragraph = doc.firstChild as! Paragraph
        assertText("Test ", paragraph.firstChild!)
        assertText("[foo]", paragraph.lastChild!)
    }

    func testFootnoteInLink() {
        // Expected to behave the same way as a link within a link, see
        // https://spec.commonmark.org/0.31.2/#example-518
        // i.e. the first (inner) link is parsed, which means the outer one becomes plain text,
        // as nesting links is not allowed.
        let doc =
            Self.parser.parse(
                "[link with footnote ref [^1]](https://example.com)\n\n[^1]: footnote\n")
        let ref: FootnoteReference = find(doc, FootnoteReference.self)
        XCTAssertEqual(ref.label, "1")
        let paragraph = doc.firstChild!
        assertText("[link with footnote ref ", paragraph.firstChild!)
        assertText("](https://example.com)", paragraph.lastChild!)
    }

    func testFootnoteWithMarkerInLink() {
        let doc =
            Self.parser.parse(
                "[link with footnote ref ![^1]](https://example.com)\n\n[^1]: footnote\n")
        let ref: FootnoteReference = find(doc, FootnoteReference.self)
        XCTAssertEqual(ref.label, "1")
        let paragraph = doc.firstChild!
        assertText("[link with footnote ref !", paragraph.firstChild!)
        assertText("](https://example.com)", paragraph.lastChild!)
    }

    func testInlineFootnote() {
        let ext = FootnotesExtension(inlineFootnotes: true)
        let parser = Parser { $0.extensions = [ext] }

        do {
            let doc = parser.parse("Test ^[inline footnote]")
            assertText("Test ", doc.firstChild!.firstChild!)
            let fn: InlineFootnote = find(doc, InlineFootnote.self)
            assertText("inline footnote", fn.firstChild!)
        }

        do {
            let doc = parser.parse("Test \\^[not inline footnote]")
            assertNone(doc, InlineFootnote.self)
        }

        do {
            let doc = parser.parse("Test ^[not inline footnote")
            assertNone(doc, InlineFootnote.self)
            let t = doc.firstChild!.firstChild!
            assertText("Test ^[not inline footnote", t)
        }

        do {
            // This is a tricky one because the code span in the link text
            // includes the `]` (and doesn't need to be escaped). Therefore
            // inline footnote parsing has to do full link text parsing/inline parsing.
            // https://spec.commonmark.org/0.31.2/#link-text
            let doc = parser.parse("^[test `bla]`]")
            let fn: InlineFootnote = find(doc, InlineFootnote.self)
            assertText("test ", fn.firstChild!)
            let code = fn.firstChild!.next!
            XCTAssertEqual((code as! Code).literal, "bla]")
        }

        do {
            let doc = parser.parse("^[with a [link](url)]")
            let fn: InlineFootnote = find(doc, InlineFootnote.self)
            assertText("with a ", fn.firstChild!)
            let link = fn.firstChild!.next!
            XCTAssertEqual((link as! Link).destination, "url")
        }
    }

    func testSourcePositions() {
        let parser = Parser {
            $0.extensions = Self.extensions
            $0.includeSourceSpans = .blocksAndInlines
        }

        let doc = parser.parse("Test [^foo]\n\n[^foo]: /url\n")
        let ref: FootnoteReference = find(doc, FootnoteReference.self)
        XCTAssertEqual(ref.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 5, inputIndex: 5, length: 6)])

        let def: FootnoteDefinition = find(doc, FootnoteDefinition.self)
        XCTAssertEqual(def.sourceSpans, [SourceSpan(lineIndex: 2, columnIndex: 0, inputIndex: 13, length: 12)])
    }

    // MARK: - helpers

    private func assertNone<T>(_ parent: Node, _ nodeClass: T.Type, file: StaticString = #filePath, line: UInt = #line) {
        let found: T? = tryFind(parent, nodeClass)
        XCTAssertNil(found, "Node \(parent) containing \(nodeClass)", file: file, line: line)
    }

    private func find<T>(_ parent: Node, _ nodeClass: T.Type, file: StaticString = #filePath, line: UInt = #line) -> T {
        guard let result: T = tryFind(parent, nodeClass) else {
            XCTFail("Could not find a \(nodeClass) node in \(parent)", file: file, line: line)
            fatalError("Could not find node")
        }
        return result
    }

    private func tryFind<T>(_ parent: Node, _ nodeClass: T.Type) -> T? {
        findAll(parent, nodeClass).first
    }

    private func findAll<T>(_ parent: Node, _ nodeClass: T.Type) -> [T] {
        var nodes: [T] = []
        var node = parent.firstChild
        while let current = node {
            if let match = current as? T {
                nodes.append(match)
            }
            nodes.append(contentsOf: findAll(current, nodeClass))
            node = current.next
        }
        return nodes
    }

    private func assertText(_ expected: String, _ node: Node, file: StaticString = #filePath, line: UInt = #line) {
        let text = node as? Text
        XCTAssertEqual(text?.literal, expected, file: file, line: line)
    }
}
