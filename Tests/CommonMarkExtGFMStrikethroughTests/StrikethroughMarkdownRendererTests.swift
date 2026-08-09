import XCTest
import CommonMark
import CommonMarkExtGFMStrikethrough

/// 移植自 commonmark-ext-gfm-strikethrough/.../StrikethroughMarkdownRendererTest.java
final class StrikethroughMarkdownRendererTests: XCTestCase {

    private static let extensions: [any Extension] = [StrikethroughExtension.create()]
    private static let parser = Parser.builder().extensions(extensions).build()
    private static let renderer = MarkdownRenderer.builder().extensions(extensions).build()

    func testStrikethrough() {
        assertRoundTrip("~foo~ ~bar~\n")
        assertRoundTrip("~~foo~~ ~~bar~~\n")
        assertRoundTrip("~~f\\~oo~~ ~~bar~~\n")

        assertRoundTrip("\\~foo\\~\n")
    }

    private func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }

    private func assertRoundTrip(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(render(input), input, file: file, line: line)
    }
}
