import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/test/SpecCrLfCoreTest.java
///
/// 与 SpecCoreTests 相同,但解析前把换行符转换为 Windows 风格 CR+LF。
final class SpecCrLfCoreTests: XCTestCase {

    private static let parser = Parser.builder().build()
    // The spec says URL-escaping is optional, but the examples assume that it's enabled.
    private static let renderer = HtmlRenderer.builder().percentEncodeUrls(true).build()

    func testHtmlRendering() {
        for example in ExampleReader.readExamples(TestResources.spec(in: testResourceBundle)) {
            let actual = render(example.source)
            let expected = Asserts.showTabs(example.html + "\n\n" + example.source)
            let actualShown = Asserts.showTabs(actual + "\n\n" + example.source)
            XCTAssertEqual(actualShown, expected, "\(example)")
        }
    }

    private func render(_ source: String) -> String {
        let windowsStyle = source.replacingOccurrences(of: "\n", with: "\r\n")
        return Self.renderer.render(Self.parser.parse(windowsStyle))
    }
}
