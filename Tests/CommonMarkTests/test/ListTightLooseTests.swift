import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/test/ListTightLooseTest.java
final class ListTightLooseTests: XCTestCase, RenderingTestCase {

    func testTight() {
        assertRendering(
            "- foo\n- bar\n+ baz\n",
            "<ul>\n<li>foo</li>\n<li>bar</li>\n</ul>\n<ul>\n<li>baz</li>\n</ul>\n")
    }

    func testLoose() {
        assertRendering(
            "- foo\n\n- bar\n\n\n- baz\n",
            """
            <ul>
            <li>
            <p>foo</p>
            </li>
            <li>
            <p>bar</p>
            </li>
            <li>
            <p>baz</p>
            </li>
            </ul>

            """)
    }

    func testLooseNested() {
        assertRendering(
            "- foo\n  - bar\n\n\n    baz\n",
            """
            <ul>
            <li>foo
            <ul>
            <li>
            <p>bar</p>
            <p>baz</p>
            </li>
            </ul>
            </li>
            </ul>

            """)
    }

    func testLooseNested2() {
        assertRendering(
            "- a\n  - b\n\n    c\n- d\n",
            """
            <ul>
            <li>a
            <ul>
            <li>
            <p>b</p>
            <p>c</p>
            </li>
            </ul>
            </li>
            <li>d</li>
            </ul>

            """)
    }

    func testLooseOuter() {
        assertRendering(
            "- foo\n  - bar\n\n\n  baz\n",
            """
            <ul>
            <li>
            <p>foo</p>
            <ul>
            <li>bar</li>
            </ul>
            <p>baz</p>
            </li>
            </ul>

            """)
    }

    func testLooseListItem() {
        assertRendering(
            "- one\n\n  two\n",
            """
            <ul>
            <li>
            <p>one</p>
            <p>two</p>
            </li>
            </ul>

            """)
    }

    func testTightWithBlankLineAfter() {
        assertRendering(
            "- foo\n- bar\n\n",
            "<ul>\n<li>foo</li>\n<li>bar</li>\n</ul>\n")
    }

    func testTightListWithCodeBlock() {
        assertRendering(
            "- a\n- ```\n  b\n\n\n  ```\n- c\n",
            """
            <ul>
            <li>a</li>
            <li>
            <pre><code>b


            </code></pre>
            </li>
            <li>c</li>
            </ul>

            """)
    }

    func testTightListWithCodeBlock2() {
        assertRendering(
            "* foo\n  ```\n  bar\n\n  ```\n  baz\n",
            """
            <ul>
            <li>foo
            <pre><code>bar

            </code></pre>
            baz</li>
            </ul>

            """)
    }

    func testLooseEmptyListItem() {
        assertRendering(
            "* a\n*\n\n* c",
            """
            <ul>
            <li>
            <p>a</p>
            </li>
            <li></li>
            <li>
            <p>c</p>
            </li>
            </ul>

            """)
    }

    func testLooseBlankLineAfterCodeBlock() {
        assertRendering(
            "1. ```\n   foo\n   ```\n\n   bar\n",
            """
            <ol>
            <li>
            <pre><code>foo
            </code></pre>
            <p>bar</p>
            </li>
            </ol>

            """)
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }

    private static let parser = Parser.builder().build()
    private static let renderer = HtmlRenderer.builder().build()
}
