import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/AbstractVisitorTest.java
final class AbstractVisitorTests: XCTestCase {

    /// Java 匿名 AbstractVisitor 子类 → Swift 具体子类
    private final class CodeReplacingVisitor: AbstractVisitor {
        override func visit(_ text: Text) {
            text.insertAfter(Code(text.literal))
            text.unlink()
        }
    }

    func testReplacingNodeInVisitorShouldNotDestroyVisitOrder() {
        let visitor = CodeReplacingVisitor()

        let paragraph = Paragraph()
        paragraph.appendChild(Text("foo"))
        paragraph.appendChild(Text("bar"))

        paragraph.accept(visitor)

        assertCode("foo", paragraph.firstChild)
        assertCode("bar", paragraph.firstChild?.next)
        XCTAssertNil(paragraph.firstChild?.next?.next)
        assertCode("bar", paragraph.lastChild)
    }

    private func assertCode(_ expectedLiteral: String, _ node: Node?) {
        guard let code = node as? Code else {
            XCTFail("Expected Code node, got \(String(describing: node))")
            return
        }
        XCTAssertEqual(code.literal, expectedLiteral)
    }
}
