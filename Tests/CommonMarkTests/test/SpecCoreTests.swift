import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/test/SpecCoreTest.java
///
/// XCTest 无参数化测试:遍历全部示例,逐例断言(失败信息含示例编号/章节)。
final class SpecCoreTests: XCTestCase {

    private static let parser = Parser.builder().build()
    // The spec says URL-escaping is optional, but the examples assume that it's enabled.
    private static let renderer = HtmlRenderer.builder().percentEncodeUrls(true).build()

    func testTextNodesContiguous() {
        for example in ExampleReader.readExamples(TestResources.spec(in: testResourceBundle)) {
            let source = example.source
            let node = Self.parser.parse(source)
            node.accept(ContiguityCheckVisitor(source: source, example: example))
        }
    }

    func testHtmlRendering() {
        for example in ExampleReader.readExamples(TestResources.spec(in: testResourceBundle)) {
            let actual = Self.renderer.render(Self.parser.parse(example.source))
            let expected = Asserts.showTabs(example.html + "\n\n" + example.source)
            let actualShown = Asserts.showTabs(actual + "\n\n" + example.source)
            XCTAssertEqual(actualShown, expected, "\(example)")
        }
    }

    private final class ContiguityCheckVisitor: AbstractVisitor {
        let source: String
        let example: Example

        init(source: String, example: Example) {
            self.source = source
            self.example = example
        }

        override func visitChildren(_ parent: Node) {
            if parent is Text && parent.firstChild != nil {
                XCTFail(
                    "Text node is not allowed to have children, literal is \"\((parent as! Text).literal ?? "")\", \(example)")
            }
            var lastText = false
            var node = parent.firstChild
            while let current = node {
                if let textNode = current as? Text {
                    if lastText {
                        XCTFail(
                            "Adjacent text nodes found, second node literal is \"\(textNode.literal ?? "")\", source:\n\(source), \(example)")
                    }
                    lastText = true
                } else {
                    lastText = false
                }
                node = current.next
            }
            super.visitChildren(parent)
        }
    }
}
