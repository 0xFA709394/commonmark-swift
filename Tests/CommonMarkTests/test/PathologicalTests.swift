import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/test/PathologicalTest.java
///
/// 偏差说明:Java 的 @Timeout(3s) 无 XCTest 直接对应,不强制;渲染器为递归实现,
/// 深度受 maxInlineNesting 默认 100 限制的用例行为一致。
final class PathologicalTests: XCTestCase, RenderingTestCase {

    private var x = 100_000

    private static let parser = Parser.builder().build()
    private static let renderer = HtmlRenderer.builder().build()

    func testNestedStrongEmphasis() {
        // This is about parsing/rendering capacity, not about maxInlineNesting (which defaults
        // to 100 and would otherwise cap this at a much shallower depth even though every level
        // here is a distinct, unambiguous emphasis/strong pair) -- so the limit is disabled and
        // depth is instead limited by the stack size, because the visitor is recursive.
        x = 500
        let source = String(repeating: "*a **a ", count: x) + "b" + String(repeating: " a** a*", count: x)
        let expected =
            "<p>"
            + String(repeating: "<em>a <strong>a ", count: x)
            + "b"
            + String(repeating: " a</strong> a</em>", count: x)
            + "</p>\n"

        let parser = Parser.builder().maxInlineNesting(Int.max).build()
        let renderer = HtmlRenderer.builder().build()
        Asserts.assertRendering(source, expected: expected, actual: renderer.render(parser.parse(source)))
    }

    func testEmphasisClosersWithNoOpeners() {
        assertRendering(
            String(repeating: "a_ ", count: x),
            "<p>" + String(repeating: "a_ ", count: x - 1) + "a_</p>\n")
    }

    func testEmphasisOpenersWithNoClosers() {
        assertRendering(
            String(repeating: "_a ", count: x),
            "<p>" + String(repeating: "_a ", count: x - 1) + "_a</p>\n")
    }

    func testLinkClosersWithNoOpeners() {
        assertRendering(
            String(repeating: "a] ", count: x),
            "<p>" + String(repeating: "a] ", count: x - 1) + "a]</p>\n")
    }

    func testLinkOpenersWithNoClosers() {
        assertRendering(
            String(repeating: "[a ", count: x),
            "<p>" + String(repeating: "[a ", count: x - 1) + "[a</p>\n")
    }

    func testLinkOpenersAndEmphasisClosers() {
        assertRendering(
            String(repeating: "[ a_ ", count: x),
            "<p>" + String(repeating: "[ a_ ", count: x - 1) + "[ a_</p>\n")
    }

    func testMismatchedOpenersAndClosers() {
        assertRendering(
            String(repeating: "*a_ ", count: x),
            "<p>" + String(repeating: "*a_ ", count: x - 1) + "*a_</p>\n")
    }

    func testOpenerSearchLowerBound() {
        let s = "a**b" + String(repeating: "c* ", count: 80_000)  // ~240 KB
        assertRendering(s, "<p>" + s.trimmingCharacters(in: .whitespacesAndNewlines) + "</p>\n")
    }

    func testNestedBrackets() {
        assertRendering(
            String(repeating: "[", count: x) + "a" + String(repeating: "]", count: x),
            "<p>" + String(repeating: "[", count: x) + "a" + String(repeating: "]", count: x) + "</p>\n")
    }

    func testNestedBlockQuotes() {
        // this is limited by the stack size because visitor is recursive
        x = 1000
        let source = String(repeating: "> ", count: x) + "a\n"
        let expected =
            String(repeating: "<blockquote>\n", count: x) + "<p>a</p>\n"
            + String(repeating: "</blockquote>\n", count: x)

        let parser = Parser.builder().maxOpenBlockParsers(Int.max).build()
        let renderer = HtmlRenderer.builder().build()
        Asserts.assertRendering(source, expected: expected, actual: renderer.render(parser.parse(source)))
    }

    func testHugeHorizontalRule() {
        assertRendering(String(repeating: "*", count: 10000) + "\n", "<hr />\n")
    }

    func testBackslashInLink() {
        // See https://github.com/commonmark/commonmark.js/issues/157
        assertRendering(
            "[" + String(repeating: "\\", count: x) + "\n",
            "<p>" + "[" + String(repeating: "\\", count: x / 2) + "</p>\n")
    }

    func testUnclosedInlineLinks() {
        // See https://github.com/commonmark/commonmark.js/issues/129
        assertRendering(
            String(repeating: "[](", count: x) + "\n",
            "<p>" + String(repeating: "[](", count: x) + "</p>\n")
    }

    // The following cases each start an inline HTML construct whose terminator never occurs, so
    // every occurrence used to scan the rest of the input again. They all contain a `>` close to
    // each `<` so that the separate autolink scan for `>` stays cheap and only the inline HTML
    // scanning is measured. The leading text keeps the line from starting with `<`, which would
    // parse as an HTML block instead.

    func testHtmlProcessingInstructionsWithNoEnd() {
        // `?>` never occurs because of the space
        assertRendering(
            String(repeating: "x <? >", count: x),
            "<p>" + String(repeating: "x &lt;? &gt;", count: x) + "</p>\n")
    }

    func testHtmlCommentsWithNoEnd() {
        // `-->` never occurs because of the space
        assertRendering(
            String(repeating: "x <!-- >", count: x),
            "<p>" + String(repeating: "x &lt;!-- &gt;", count: x) + "</p>\n")
    }

    func testHtmlCdataWithNoEnd() {
        // `]]>` never occurs, there's no `]` at all
        assertRendering(
            String(repeating: "x <![CDATA[ >", count: x),
            "<p>" + String(repeating: "x &lt;![CDATA[ &gt;", count: x) + "</p>\n")
    }

    func testAutolinkWithoutCloser() {
        let count = 160_000
        // 160 KB, no '>'
        let source = String(repeating: "<", count: count)
        assertRendering(source, "<p>" + String(repeating: "&lt;", count: count) + "</p>\n")
    }

    func testBackticksDistinctLengths() {
        var sb = ""
        // ~4.5 MB
        for i in 1...3000 {
            sb.append(String(repeating: "`", count: i))
            sb.append("x")
        }
        let source = sb
        assertRendering(source, "<p>" + source + "</p>\n")
    }

    func testHtmlBlockAttributes() {
        // ~8 KB: "<a a a a ..." (no closing '>')
        let s = "<a" + String(repeating: " a", count: 4000)
        assertRendering(s, "<p>&lt;a" + String(repeating: " a", count: 4000) + "</p>\n")
    }

    func testAutolinkEmail() {
        // ~8 KB autolink
        let email = "a@" + String(repeating: "a.", count: 4000) + "a"
        let s = "<" + email + ">"
        assertRendering(s, "<p><a href=\"mailto:" + email + "\">" + email + "</a></p>\n")
    }

    // The following cases all nest inline nodes one level deeper for a small, constant amount of
    // input, which would break the recursive renderer. They differ in how the nesting comes
    // about, and are all limited by maxInlineNesting (which defaults to 100).

    func testNestedEmphasisSamePair() {
        // The same pair of runs is matched over and over, two characters at a time.
        let n = 40_000
        assertNestingLimited(String(repeating: "*", count: n) + "x" + String(repeating: "*", count: n))
    }

    func testNestedEmphasisReusedOpener() {
        // One long run is matched against a series of single-character closers, each of which is
        // used up immediately, so only the opener is reused.
        let n = 40_000
        assertNestingLimited(
            String(repeating: "*", count: n) + "x" + String(repeating: "*", count: n)
                + String(repeating: "b*", count: n))
    }

    func testNestedEmphasisDifferentDelimiters() {
        // Every level uses a different pair of runs, so no single delimiter is reused.
        let n = 40_000
        assertNestingLimited(String(repeating: "*a ", count: n) + String(repeating: " b*", count: n))
    }

    func testNestedImages() {
        // Images can contain images (unlike links, which can't contain links).
        let n = 40_000
        assertNestingLimited(String(repeating: "![", count: n) + "x" + String(repeating: "](u)", count: n))
    }

    func testNestedEmphasisAndImagesInterleaved() {
        // Alternating between the two, to check that neither can be used to hide nesting from
        // the limit of the other.
        let n = 20_000
        assertNestingLimited(String(repeating: "*![", count: n) + "x" + String(repeating: "](u)*", count: n))
        assertNestingLimited(String(repeating: "![*", count: n) + "x" + String(repeating: "*](u)", count: n))
    }

    /// Assert that the source can be parsed and rendered without a stack overflow, and that the
    /// resulting tree is not nested much deeper than the default `maxInlineNesting` of 100
    /// (a few levels of slack for the block nodes and for a limit being applied one level late).
    private func assertNestingLimited(_ source: String) {
        let document = Parser.builder().build().parse(source)

        XCTAssertLessThan(nesting(document), 110)

        // Doesn't crash (the renderer is recursive).
        _ = HtmlRenderer.builder().build().render(document)
    }

    /// The depth of the deepest node, determined without recursion.
    private func nesting(_ document: Node) -> Int {
        var nodes: [Node] = [document]
        var depths: [Int] = [0]

        var maxDepth = 0
        while !nodes.isEmpty {
            let node = nodes.removeLast()
            let depth = depths.removeLast()
            maxDepth = max(maxDepth, depth)
            var child = node.firstChild
            while let current = child {
                nodes.append(current)
                depths.append(depth + 1)
                child = current.next
            }
        }
        return maxDepth
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }

    /// 宽兄弟链(40k 同层节点)在小栈线程上释放:ARC dealloc 级联递归曾栈溢出(SEGV)。
    /// Java 依赖 GC 无此问题;Swift 版在 Node.deinit 中迭代断开 next 链,释放为平坦循环。
    func testDeallocOfWideSiblingChainDoesNotOverflowStack() {
        let finished = expectation(description: "dealloc finished")
        let thread = Thread {
            func buildAndDrop() {
                let document = Document()
                let paragraph = Paragraph()
                document.appendChild(paragraph)
                for _ in 0..<40_000 {
                    paragraph.appendChild(Text("x"))
                }
            } // document/paragraph 离开作用域,整树在此线程释放
            buildAndDrop()
            finished.fulfill()
        }
        thread.stackSize = 512 * 1024
        thread.start()
        waitForExpectations(timeout: 30)
    }

    /// 深父子链(50k 层嵌套)在小栈线程上释放:与兄弟链同理,dealloc 级联曾栈溢出。
    func testDeallocOfDeepChildChainDoesNotOverflowStack() {
        let finished = expectation(description: "dealloc finished")
        let thread = Thread {
            func buildAndDrop() {
                let document = Document()
                var parent: Node = document
                for _ in 0..<50_000 {
                    let child = Emphasis()
                    parent.appendChild(child)
                    parent = child
                }
            } // document 离开作用域,整树在此线程释放
            buildAndDrop()
            finished.fulfill()
        }
        thread.stackSize = 512 * 1024
        thread.start()
        waitForExpectations(timeout: 30)
    }
}
