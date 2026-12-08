import XCTest
@testable import CommonMark

/// Node 基础行为测试(Java `toString()` 等价物等)
final class NodeTests: XCTestCase {

    /// `description` 应通过 `CustomStringConvertible` 生效:
    /// 字符串插值、`String(describing:)`、`print` 都应得到 "ClassName{attributes}"。
    func testDescriptionViaStringConvertible() {
        let text = Text("hello")
        XCTAssertEqual(text.description, "Text{literal=hello}")
        XCTAssertEqual("\(text)", "Text{literal=hello}")
        XCTAssertEqual(String(describing: text), "Text{literal=hello}")
    }

    /// Java `Block.setParent` 允许 nil(`if (parent != null && !(parent instanceof Block))`);
    /// 此前 Swift 的 precondition 拒绝 nil,导致对无父节点的 Block 做兄弟插入时陷阱。
    func testBlockSetParentAllowsNil() {
        let paragraph = Paragraph()
        paragraph.setParent(nil) // 不得触发 precondition

        // 对无父节点的兄弟链插入(Java 中合法):不应崩溃
        let a = Paragraph()
        let b = Paragraph()
        a.insertAfter(b)
        XCTAssertTrue(a.next === b)
        XCTAssertTrue(b.previous === a)
    }

    /// AsciiMatcher 传反向区间应与 Java 一致(空区间,不匹配任何字符),
    /// 而非 UInt8 自增溢出陷阱(debug)/环绕(release)。
    func testAsciiMatcherDescendingRangeIsEmpty() {
        let matcher = AsciiMatcher().including(range: "9", through: "0")
        XCTAssertFalse(matcher.matches("5"))
        XCTAssertFalse(matcher.matches("0"))
        XCTAssertFalse(matcher.matches("9"))
        // 正向区间不受影响
        let digits = AsciiMatcher().including(range: "0", through: "9")
        XCTAssertTrue(digits.matches("5"))
        XCTAssertFalse(digits.matches("a"))
    }

    func testSourceSpansCanBeAssignedAndAppended() {
        let node = Text("text")
        let first = SourceSpan(lineIndex: 0, columnIndex: 0, inputIndex: 0, length: 1)
        let second = SourceSpan(lineIndex: 0, columnIndex: 1, inputIndex: 1, length: 1)

        XCTAssertTrue(node.sourceSpans.isEmpty)
        node.sourceSpans = [first]
        XCTAssertEqual(node.sourceSpans, [first])
        node.appendSourceSpan(second)
        XCTAssertEqual(node.sourceSpans, [first, second])

        node.sourceSpans = []
        XCTAssertTrue(node.sourceSpans.isEmpty)
    }

    func testAsciiMatcherIncludingReturnsModifiedCopy() {
        let base = AsciiMatcher("a")
        let expanded = base.including("b").including(range: "0", through: "9")

        XCTAssertTrue(base.matches("a"))
        XCTAssertFalse(base.matches("b"))
        XCTAssertFalse(base.matches("5"))
        XCTAssertTrue(expanded.matches("a"))
        XCTAssertTrue(expanded.matches("b"))
        XCTAssertTrue(expanded.matches("5"))

        let copy = AsciiMatcher(expanded).including("#")
        XCTAssertTrue(copy.matches("#"))
        XCTAssertFalse(expanded.matches("#"))
    }
}
