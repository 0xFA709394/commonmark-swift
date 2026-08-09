import XCTest
import CommonMark
import CommonMarkExtGFMStrikethrough
import CommonMarkTestUtil

/// 移植自 commonmark-ext-gfm-strikethrough/.../StrikethroughSpecTest.java
final class StrikethroughSpecTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [StrikethroughExtension.create()]
    private static let parser = Parser.builder().extensions(extensions).build()
    private static let renderer = HtmlRenderer.builder().extensions(extensions).build()

    func testHtmlRendering() {
        for example in ExampleReader.readExamples(TestResources.gfmSpec(in: testResourceBundle), "strikethrough") {
            let actual = render(example.source)
            let expectedShown = Asserts.showTabs(example.html + "\n\n" + example.source)
            let actualShown = Asserts.showTabs(actual + "\n\n" + example.source)
            XCTAssertEqual(actualShown, expectedShown, "\(example)")
        }
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
