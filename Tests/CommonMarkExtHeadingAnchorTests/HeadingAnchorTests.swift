import XCTest
import CommonMark
import CommonMarkExtHeadingAnchor
import CommonMarkTestUtil

/// 移植自 commonmark-ext-heading-anchor/.../HeadingAnchorTest.java
final class HeadingAnchorTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [HeadingAnchorExtension.create()]
    private static let parser = Parser.builder().build()
    private static let renderer = HtmlRenderer.builder().extensions(extensions).build()

    func testBaseCaseSingleHeader() {
        assertRendering("# Heading here\n", "<h1 id=\"heading-here\">Heading here</h1>\n")
    }

    func testSingleHeaderWithCodeBlock() {
        assertRendering(
            "Hi there\n# Heading `here`\n",
            "<p>Hi there</p>\n<h1 id=\"heading-here\">Heading <code>here</code></h1>\n")
    }

    func testDuplicateHeadersMakeUniqueIds() {
        assertRendering(
            "# Heading here\n# Heading here\n",
            "<h1 id=\"heading-here\">Heading here</h1>\n<h1 id=\"heading-here-1\">Heading here</h1>\n")
    }

    func testSupplementalDiacriticalMarks() {
        assertRendering("# a\u{1DC0}", "<h1 id=\"a\u{1DC0}\">a\u{1DC0}</h1>\n")
    }

    func testUndertieUnicodeDisplayed() {
        assertRendering("# undertie \u{203F}", "<h1 id=\"undertie-\u{203F}\">undertie \u{203F}</h1>\n")
    }

    func testExplicitHeaderCollision() {
        // 偏差修复:第三个标题在 Java 中会生成与第二个重复的 "header-1";
        // Swift 版保证同一次渲染内 id 唯一,冲突时递增后缀重试。
        assertRendering(
            "# Header\n# Header\n# Header-1\n",
            """
            <h1 id="header">Header</h1>
            <h1 id="header-1">Header</h1>
            <h1 id="header-1-1">Header-1</h1>

            """)
    }

    func testExplicitHeaderCollisionReverseOrder() {
        // 显式标题先占用 "header-1" 时,后续重复标题的去重后缀必须跳过它
        assertRendering(
            "# Header-1\n# Header\n# Header\n",
            """
            <h1 id="header-1">Header-1</h1>
            <h1 id="header">Header</h1>
            <h1 id="header-2">Header</h1>

            """)
    }

    func testCaseIsIgnoredWhenComparingIds() {
        assertRendering(
            "# HEADING here\n# heading here\n",
            """
            <h1 id="heading-here">HEADING here</h1>
            <h1 id="heading-here-1">heading here</h1>

            """)
    }

    func testNestedBlocks() {
        assertRendering(
            "## `h` `e` **l** *l* o\n",
            "<h2 id=\"h-e-l-l-o\"><code>h</code> <code>e</code> <strong>l</strong> <em>l</em> o</h2>\n")
    }

    func testBoldEmphasisCharacters() {
        assertRendering(
            "# _hello_ **there**",
            "<h1 id=\"hello-there\"><em>hello</em> <strong>there</strong></h1>\n")
    }

    func testStrongEmphasis() {
        assertRendering(
            "# _**Hi there**_\n",
            "<h1 id=\"hi-there\"><em><strong>Hi there</strong></em></h1>\n")
    }

    func testMultipleSpacesKept() {
        assertRendering("# Hi  There\n", "<h1 id=\"hi--there\">Hi  There</h1>\n")
    }

    func testNonAsciiCharacterHeading() {
        assertRendering("# bär\n", "<h1 id=\"bär\">bär</h1>\n")
    }

    func testCombiningDiaeresis() {
        assertRendering("# Product\u{036D}\u{036B}\n", "<h1 id=\"product\u{036D}\u{036B}\">Product\u{036D}\u{036B}</h1>\n")
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
