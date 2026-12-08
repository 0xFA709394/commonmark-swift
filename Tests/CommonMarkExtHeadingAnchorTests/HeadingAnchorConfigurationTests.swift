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

    func testIdGeneratorDirectConfigurationAndUniqueness() {
        let generator = IdGenerator(defaultId: "fallback", prefix: "pre-", suffix: "-post")

        XCTAssertEqual(generator.generateID(for: "Hello world"), "pre-hello-world-post")
        XCTAssertEqual(generator.generateID(for: "Hello world"), "pre-hello-world-1-post")
        XCTAssertEqual(generator.generateID(for: ""), "pre-fallback-post")
        XCTAssertEqual(generator.generateID(for: nil), "pre-fallback-1-post")
    }

    func testLegacyIdGeneratorAPI() {
        let generator = IdGenerator.builder().defaultId("fallback").prefix("pre-").suffix("-post").build()

        XCTAssertEqual(generator.generateId("Hello world"), "pre-hello-world-post")
        XCTAssertEqual(generator.generateID(for: "Hello world"), "pre-hello-world-1-post")
        XCTAssertEqual(generator.generateId(nil), "pre-fallback-post")
    }

    private func doRender(_ renderer: HtmlRenderer, _ text: String) -> String {
        renderer.render(Self.parser.parse(text))
    }
}
