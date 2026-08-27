import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 回归测试:processDelimiters 中"无匹配 opener 且自身不能 open 的 closer"被移除后,
/// 其后的分隔符必须继续参与处理(此前 removeDelimiter 断开链后读到 nil,循环提前退出)。
final class EmphasisDelimiterProcessingTests: XCTestCase, RenderingTestCase {

    private static let parser = Parser.builder().build()
    private static let renderer = HtmlRenderer.builder().build()

    func testEmphasisAfterUnmatchedCloserThatCannotOpen() {
        assertRendering("*a* b* c *d*", "<p><em>a</em> b* c <em>d</em></p>\n")
    }

    func testStrongAfterUnmatchedCloserThatCannotOpen() {
        assertRendering("**a** b** c **d**", "<p><strong>a</strong> b** c <strong>d</strong></p>\n")
    }

    func testUnderscoreEmphasisAfterUnmatchedCloser() {
        assertRendering("_a_ b_ c _d_", "<p><em>a</em> b_ c <em>d</em></p>\n")
    }

    func testMultipleUnmatchedClosersThenMatch() {
        assertRendering(
            "*a* x* *b* y* *c*",
            "<p><em>a</em> x* <em>b</em> y* <em>c</em></p>\n")
    }

    func testUnmatchedCloserInsideLinkText() {
        assertRendering(
            "[*a* b* c *d*](/u)",
            "<p><a href=\"/u\"><em>a</em> b* c <em>d</em></a></p>\n")
    }

    func testCloserThatCanAlsoOpenIsKeptAsOpenerForLater() {
        // 中间的 `*` 既可 open 又可 close:作为 closer 无匹配时保留在栈中,
        // 仍可作为后续 closer 的 opener(若被误删则输出 `a*b*`)。
        assertRendering("a*b*", "<p>a<em>b</em></p>\n")
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
