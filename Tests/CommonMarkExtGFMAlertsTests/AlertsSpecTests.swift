import XCTest
import CommonMark
import CommonMarkExtGFMAlerts
import CommonMarkTestUtil

/// 移植自 commonmark-ext-gfm-alerts/.../AlertsSpecTest.java
final class AlertsSpecTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [AlertsExtension.create()]
    private static let parser = Parser.builder().extensions(extensions).build()
    // Use softbreak("<br>") to match GitHub's rendering for easier comparison with GitHub API
    // output.
    private static let renderer = HtmlRenderer.builder().extensions(extensions).softbreak("<br>\n").build()

    func testHtmlRendering() {
        let spec =
            testResourceBundle.url(forResource: "alerts-spec", withExtension: "txt", subdirectory: "Resources")
            ?? testResourceBundle.url(forResource: "alerts-spec", withExtension: "txt")!
        for example in ExampleReader.readExamples(spec, "alert") {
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
