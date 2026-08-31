import XCTest
import CommonMark
import CommonMarkExtHeadingAnchor

/// 移植自 commonmark-ext-heading-anchor/.../HeadingAnchorConfigurationTest.java
final class HeadingAnchorConfigurationTests: XCTestCase {

    private static let parser = Parser()

    private func buildRenderer(_ defaultId: String, _ prefix: String, _ suffix: String) -> HtmlRenderer {
        let ext = HeadingAnchorExtension(defaultId: defaultId, idPrefix: prefix, idSuffix: suffix)
        return HtmlRenderer { $0.extensions = [ext] }
    }

    func testDefaultConfigurationHasNoAdditions() {
        let renderer =
            HtmlRenderer { $0.extensions = [HeadingAnchorExtension()] }
        XCTAssertEqual(doRender(renderer, "# "), "<h1 id=\"id\"></h1>\n")
    }

    func testDefaultIdWhenNoTextOnHeader() {
        let renderer = buildRenderer("defid", "", "")
        XCTAssertEqual(doRender(renderer, "# "), "<h1 id=\"defid\"></h1>\n")
    }

    func testPrefixAddedToHeader() {
        let renderer = buildRenderer("", "pre-", "")
        XCTAssertEqual(doRender(renderer, "# text"), "<h1 id=\"pre-text\">text</h1>\n")
    }

    func testSuffixAddedToHeader() {
        let renderer = buildRenderer("", "", "-post")
        XCTAssertEqual(doRender(renderer, "# text"), "<h1 id=\"text-post\">text</h1>\n")
    }

    private func doRender(_ renderer: HtmlRenderer, _ text: String) -> String {
        renderer.render(Self.parser.parse(text))
    }
}
