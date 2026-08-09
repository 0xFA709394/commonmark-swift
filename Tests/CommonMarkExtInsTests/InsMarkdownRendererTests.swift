import XCTest
import CommonMark
import CommonMarkExtIns

/// 移植自 commonmark-ext-ins/src/test/java/org/commonmark/ext/ins/InsMarkdownRendererTest.java
final class InsMarkdownRendererTests: XCTestCase {

    private static let extensions: [any Extension] = [InsExtension.create()]
    private static let parser = Parser.builder().extensions(extensions).build()
    private static let renderer = MarkdownRenderer.builder().extensions(extensions).build()

    func testStrikethrough() {
        assertRoundTrip("++foo++\n")

        assertRoundTrip("\\+\\+foo\\+\\+\n")
    }

    private func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }

    private func assertRoundTrip(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(render(input), input, file: file, line: line)
    }
}
