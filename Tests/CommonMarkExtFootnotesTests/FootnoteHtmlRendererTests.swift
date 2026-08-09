import XCTest
import CommonMark
import CommonMarkExtFootnotes
import CommonMarkTestUtil

/// 移植自 commonmark-ext-footnotes/.../FootnoteHtmlRendererTest.java
final class FootnoteHtmlRendererTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [FootnotesExtension.create()]
    private static let parser = Parser.builder().extensions(extensions).build()
    private static let renderer = HtmlRenderer.builder().extensions(extensions).build()

    func testOne() {
        assertRendering(
            "Test [^foo]\n\n[^foo]: note\n",
            """
            <p>Test <sup class="footnote-ref"><a href="#fn-foo" id="fnref-foo" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn-foo">
            <p>note <a href="#fnref-foo" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testLabelNormalization() {
        // Labels match via their normalized form. For the href and IDs to match, rendering needs
        // to use the label from the definition consistently.
        assertRendering(
            "Test [^bar]\n\n[^BAR]: note\n",
            """
            <p>Test <sup class="footnote-ref"><a href="#fn-BAR" id="fnref-BAR" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn-BAR">
            <p>note <a href="#fnref-BAR" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testMultipleReferences() {
        // Tests a few things:
        // - Numbering is based on the reference order, not the definition order
        // - The same number is used when a definition is referenced multiple times
        // - Multiple backrefs are rendered
        assertRendering(
            "First [^foo]\n\nThen [^bar]\n\nThen [^foo] again\n\n[^bar]: b\n[^foo]: f\n",
            """
            <p>First <sup class="footnote-ref"><a href="#fn-foo" id="fnref-foo" data-footnote-ref>1</a></sup></p>
            <p>Then <sup class="footnote-ref"><a href="#fn-bar" id="fnref-bar" data-footnote-ref>2</a></sup></p>
            <p>Then <sup class="footnote-ref"><a href="#fn-foo" id="fnref-foo-2" data-footnote-ref>1</a></sup> again</p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn-foo">
            <p>f <a href="#fnref-foo" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a> <a href="#fnref-foo-2" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1-2" aria-label="Back to reference 1-2"><sup class="footnote-ref">2</sup>↩</a></p>
            </li>
            <li id="fn-bar">
            <p>b <a href="#fnref-bar" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="2" aria-label="Back to reference 2">↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testDefinitionWithTwoParagraphs() {
        // With two paragraphs, the backref <a> should be added to the second one
        assertRendering(
            "Test [^foo]\n\n[^foo]: one\n   \n    two\n",
            """
            <p>Test <sup class="footnote-ref"><a href="#fn-foo" id="fnref-foo" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn-foo">
            <p>one</p>
            <p>two <a href="#fnref-foo" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testDefinitionWithList() {
        assertRendering(
            "Test [^foo]\n\n[^foo]:\n    - one\n    - two\n",
            """
            <p>Test <sup class="footnote-ref"><a href="#fn-foo" id="fnref-foo" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn-foo">
            <ul>
            <li>one</li>
            <li>two</li>
            </ul>
            <a href="#fnref-foo" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></li>
            </ol>
            </section>

            """)
    }

    // See docs on FootnoteHtmlNodeRenderer about nested footnotes.

    func testNestedFootnotesSimple() {
        assertRendering(
            "[^foo1]\n\n[^foo1]: one [^foo2]\n[^foo2]: two\n",
            """
            <p><sup class="footnote-ref"><a href="#fn-foo1" id="fnref-foo1" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn-foo1">
            <p>one <sup class="footnote-ref"><a href="#fn-foo2" id="fnref-foo2" data-footnote-ref>2</a></sup> <a href="#fnref-foo1" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></p>
            </li>
            <li id="fn-foo2">
            <p>two <a href="#fnref-foo2" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="2" aria-label="Back to reference 2">↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testNestedFootnotesOrder() {
        // GitHub has a strange result here, the definitions are in order: 1. bar, 2. foo.
        // The reason is that the number is done based on all references in document order,
        // including references in definitions. So [^bar] from the first line is first.
        assertRendering(
            "[^foo]: foo [^bar]\n\n[^foo]\n\n[^bar]: bar\n",
            """
            <p><sup class="footnote-ref"><a href="#fn-foo" id="fnref-foo" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn-foo">
            <p>foo <sup class="footnote-ref"><a href="#fn-bar" id="fnref-bar" data-footnote-ref>2</a></sup> <a href="#fnref-foo" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></p>
            </li>
            <li id="fn-bar">
            <p>bar <a href="#fnref-bar" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="2" aria-label="Back to reference 2">↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testNestedFootnotesOrder2() {
        assertRendering(
            "[^1]\n\n[^4]: four\n[^3]: three [^4]\n[^2]: two [^4]\n[^1]: one [^2][^3]\n",
            """
            <p><sup class="footnote-ref"><a href="#fn-1" id="fnref-1" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn-1">
            <p>one <sup class="footnote-ref"><a href="#fn-2" id="fnref-2" data-footnote-ref>2</a></sup><sup class="footnote-ref"><a href="#fn-3" id="fnref-3" data-footnote-ref>3</a></sup> <a href="#fnref-1" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></p>
            </li>
            <li id="fn-2">
            <p>two <sup class="footnote-ref"><a href="#fn-4" id="fnref-4" data-footnote-ref>4</a></sup> <a href="#fnref-2" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="2" aria-label="Back to reference 2">↩</a></p>
            </li>
            <li id="fn-3">
            <p>three <sup class="footnote-ref"><a href="#fn-4" id="fnref-4-2" data-footnote-ref>4</a></sup> <a href="#fnref-3" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="3" aria-label="Back to reference 3">↩</a></p>
            </li>
            <li id="fn-4">
            <p>four <a href="#fnref-4" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="4" aria-label="Back to reference 4">↩</a> <a href="#fnref-4-2" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="4-2" aria-label="Back to reference 4-2"><sup class="footnote-ref">2</sup>↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testNestedFootnotesCycle() {
        // Footnotes can contain cycles, lol.
        assertRendering(
            "[^foo1]\n\n[^foo1]: one [^foo2]\n[^foo2]: two [^foo1]\n",
            """
            <p><sup class="footnote-ref"><a href="#fn-foo1" id="fnref-foo1" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn-foo1">
            <p>one <sup class="footnote-ref"><a href="#fn-foo2" id="fnref-foo2" data-footnote-ref>2</a></sup> <a href="#fnref-foo1" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a> <a href="#fnref-foo1-2" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1-2" aria-label="Back to reference 1-2"><sup class="footnote-ref">2</sup>↩</a></p>
            </li>
            <li id="fn-foo2">
            <p>two <sup class="footnote-ref"><a href="#fn-foo1" id="fnref-foo1-2" data-footnote-ref>1</a></sup> <a href="#fnref-foo2" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="2" aria-label="Back to reference 2">↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testNestedFootnotesUnreferenced() {
        // This should not result in any footnotes, as baz itself isn't referenced.
        // But GitHub renders bar only, with a broken backref, because bar is referenced from foo.
        assertRendering("[^foo]: foo[^bar]\n[^bar]: bar\n", "")

        // And here only 1 is rendered.
        assertRendering(
            "[^1]\n\n[^1]: one\n[^foo]: foo[^bar]\n[^bar]: bar\n",
            """
            <p><sup class="footnote-ref"><a href="#fn-1" id="fnref-1" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn-1">
            <p>one <a href="#fnref-1" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testInlineFootnotes() {
        assertRenderingInline(
            "Test ^[inline *footnote*]",
            """
            <p>Test <sup class="footnote-ref"><a href="#fn1" id="fnref1" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn1">
            <p>inline <em>footnote</em> <a href="#fnref1" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testInlineFootnotesNested() {
        assertRenderingInline(
            "Test ^[inline ^[nested]]",
            """
            <p>Test <sup class="footnote-ref"><a href="#fn1" id="fnref1" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn1">
            <p>inline <sup class="footnote-ref"><a href="#fn2" id="fnref2" data-footnote-ref>2</a></sup> <a href="#fnref1" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></p>
            </li>
            <li id="fn2">
            <p>nested <a href="#fnref2" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="2" aria-label="Back to reference 2">↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testInlineFootnoteWithReference() {
        // This is a bit tricky because the IDs need to be unique.
        assertRenderingInline(
            "Test ^[inline [^1]]\n\n[^1]: normal",
            """
            <p>Test <sup class="footnote-ref"><a href="#fn1" id="fnref1" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn1">
            <p>inline <sup class="footnote-ref"><a href="#fn-1" id="fnref-1" data-footnote-ref>2</a></sup> <a href="#fnref1" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></p>
            </li>
            <li id="fn-1">
            <p>normal <a href="#fnref-1" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="2" aria-label="Back to reference 2">↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testInlineFootnoteInsideDefinition() {
        assertRenderingInline(
            "Test [^1]\n\n[^1]: Definition ^[inline]\n",
            """
            <p>Test <sup class="footnote-ref"><a href="#fn-1" id="fnref-1" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn-1">
            <p>Definition <sup class="footnote-ref"><a href="#fn2" id="fnref2" data-footnote-ref>2</a></sup> <a href="#fnref-1" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></p>
            </li>
            <li id="fn2">
            <p>inline <a href="#fnref2" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="2" aria-label="Back to reference 2">↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testInlineFootnoteInsideDefinition2() {
        // Tricky because of the nested inline footnote which we want to visit after foo
        // (breadth-first).
        assertRenderingInline(
            "Test [^1]\n\n[^1]: Definition ^[inline ^[nested]] ^[foo]\n",
            """
            <p>Test <sup class="footnote-ref"><a href="#fn-1" id="fnref-1" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn-1">
            <p>Definition <sup class="footnote-ref"><a href="#fn2" id="fnref2" data-footnote-ref>2</a></sup> <sup class="footnote-ref"><a href="#fn3" id="fnref3" data-footnote-ref>3</a></sup> <a href="#fnref-1" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></p>
            </li>
            <li id="fn2">
            <p>inline <sup class="footnote-ref"><a href="#fn4" id="fnref4" data-footnote-ref>4</a></sup> <a href="#fnref2" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="2" aria-label="Back to reference 2">↩</a></p>
            </li>
            <li id="fn3">
            <p>foo <a href="#fnref3" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="3" aria-label="Back to reference 3">↩</a></p>
            </li>
            <li id="fn4">
            <p>nested <a href="#fnref4" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="4" aria-label="Back to reference 4">↩</a></p>
            </li>
            </ol>
            </section>

            """)
    }

    func testRenderNodesDirectly() {
        // Everything should work as expected when rendering from nodes directly (no parsing step).
        let doc = Document()
        let p = Paragraph()
        p.appendChild(Text("Test "))
        p.appendChild(FootnoteReference("foo"))
        let def = FootnoteDefinition("foo")
        let note = Paragraph()
        note.appendChild(Text("note!"))
        def.appendChild(note)
        doc.appendChild(p)
        doc.appendChild(def)

        let expected = """
            <p>Test <sup class="footnote-ref"><a href="#fn-foo" id="fnref-foo" data-footnote-ref>1</a></sup></p>
            <section class="footnotes" data-footnotes>
            <ol>
            <li id="fn-foo">
            <p>note! <a href="#fnref-foo" class="footnote-backref" data-footnote-backref data-footnote-backref-idx="1" aria-label="Back to reference 1">↩</a></p>
            </li>
            </ol>
            </section>

            """
        Asserts.assertRendering("", expected: expected, actual: Self.renderer.render(doc))
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }

    private func assertRenderingInline(_ source: String, _ expected: String) {
        let ext = FootnotesExtension.builder().inlineFootnotes(true).build()
        let parser = Parser.builder().extensions([ext]).build()
        let renderer = HtmlRenderer.builder().extensions([ext]).build()
        Asserts.assertRendering(source, expected: expected, actual: renderer.render(parser.parse(source)))
    }
}
