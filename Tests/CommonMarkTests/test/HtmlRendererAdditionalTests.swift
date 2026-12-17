import XCTest
@testable import CommonMark

final class HtmlRendererAdditionalTests: XCTestCase {

    func testScriptBlockPreservesRawContent() {
        let html = "<script>\nif (a < b) {\n  alert(\"&\");\n}\n</script>\n"
        XCTAssertEqual(render(html), html)
    }

    func testStyleBlockPreservesCss() {
        let html = "<style>\na > b { color: red; }\n</style>\n"
        XCTAssertEqual(render(html), html)
    }

    func testTextareaBlockPreservesEntitiesAndTags() {
        let html = "<textarea>\n&amp; <tag>\n</textarea>\n"
        XCTAssertEqual(render(html), html)
    }

    func testPreBlockPreservesWhitespace() {
        let html = "<pre>\n  one\n    two\n</pre>\n"
        XCTAssertEqual(render(html), html)
    }

    func testMultilineCommentBlockIsPreserved() {
        let html = "<!--\ncomment <b> & text\n-->\n"
        XCTAssertEqual(render(html), html)
    }

    func testMultilineProcessingInstructionBlockIsPreserved() {
        let html = "<?target\nvalue?>\n"
        XCTAssertEqual(render(html), html)
    }

    func testDeclarationBlockIsPreserved() {
        let html = "<!DOCTYPE html>\n"
        XCTAssertEqual(render(html), html)
    }

    func testCdataBlockPreservesMarkup() {
        let html = "<![CDATA[\n<tag>&value\n]]>\n"
        XCTAssertEqual(render(html), html)
    }

    func testBlockTagEndsAtBlankLine() {
        let source = "<section>\n*raw*\n\nnext\n"
        let expected = "<section>\n*raw*\n<p>next</p>\n"
        XCTAssertEqual(render(source), expected)
    }

    func testCompleteDivBlockIsPreserved() {
        let html = "<div><span>raw</span></div>\n"
        XCTAssertEqual(render(html), html)
    }

    func testGenericCompleteTagStartsHtmlBlock() {
        let source = "<custom-element data-value=\"1\">\n\ntext\n"
        let expected = "<custom-element data-value=\"1\">\n<p>text</p>\n"
        XCTAssertEqual(render(source), expected)
    }

    func testInlineCommentIsPreserved() {
        let source = "before <!-- note --> after"
        XCTAssertEqual(render(source), "<p>before <!-- note --> after</p>\n")
    }

    func testInlineProcessingInstructionIsPreserved() {
        let source = "before <?target data?> after"
        XCTAssertEqual(render(source), "<p>before <?target data?> after</p>\n")
    }

    func testInlineDeclarationIsPreserved() {
        let source = "before <!DOCTYPE html> after"
        XCTAssertEqual(render(source), "<p>before <!DOCTYPE html> after</p>\n")
    }

    func testInlineCdataIsPreserved() {
        let source = "before <![CDATA[<raw>&]]> after"
        XCTAssertEqual(render(source), "<p>before <![CDATA[<raw>&]]> after</p>\n")
    }

    func testInlineCommentIsEscapedWhenEnabled() {
        let source = "before <!-- note --> after"
        let expected = "<p>before &lt;!-- note --&gt; after</p>\n"
        XCTAssertEqual(render(source, escapeHtml: true), expected)
    }

    func testInlineProcessingInstructionIsEscapedWhenEnabled() {
        let source = "before <?target data?> after"
        let expected = "<p>before &lt;?target data?&gt; after</p>\n"
        XCTAssertEqual(render(source, escapeHtml: true), expected)
    }

    func testInlineCdataIsEscapedWhenEnabled() {
        let source = "before <![CDATA[<raw>&]]> after"
        let expected = "<p>before &lt;![CDATA[&lt;raw&gt;&amp;]]&gt; after</p>\n"
        XCTAssertEqual(render(source, escapeHtml: true), expected)
    }

    func testInvalidHtmlLikeTextIsEscaped() {
        let source = "invalid <1tag> && </>"
        let expected = "<p>invalid &lt;1tag&gt; &amp;&amp; &lt;/&gt;</p>\n"
        XCTAssertEqual(render(source), expected)
    }

    func testInlineCustomTagPreservesAttributes() {
        let source = "Use <x-card data-id='7' hidden> here"
        let expected = "<p>Use <x-card data-id='7' hidden> here</p>\n"
        XCTAssertEqual(render(source), expected)
    }

    private func render(_ source: String, escapeHtml: Bool = false) -> String {
        let renderer = HtmlRenderer { $0.escapeHtml = escapeHtml }
        return renderer.render(Parser().parse(source))
    }
}
