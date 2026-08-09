import XCTest
import CommonMark
import CommonMarkExtTaskListItems

/// 移植自 commonmark-ext-task-list-items/.../TaskListItemMarkdownRendererTest.java
final class TaskListItemMarkdownRendererTests: XCTestCase {

    private static let extensions: [any Extension] = [TaskListItemsExtension.create()]
    private static let parser = Parser.builder().extensions(extensions).build()
    private static let renderer = MarkdownRenderer.builder().extensions(extensions).build()

    func testCheckedRoundTrip() {
        assertRoundTrip("- [x] I am checked\n")
    }

    func testUncheckedRoundTrip() {
        assertRoundTrip("- [ ] I am unchecked\n")
    }

    func testMixedRoundTrip() {
        assertRoundTrip("- [x] I am checked\n- [ ] I am unchecked\n")
    }

    func testNestedRoundTrip() {
        assertRoundTrip("- [ ] I am unchecked\n  - [x] I am a checked child\n")
    }

    func testFormattingRoundTrip() {
        assertRoundTrip("- [x] I am **boldly** checked\n- [ ] I am *italicly* unchecked\n")
    }

    func testNonTaskListItemRoundTrip() {
        assertRoundTrip("- [x] I am checked\n- [ ] I am unchecked\n- I am not a task item\n")
    }

    func testOrderedListRoundTrip() {
        assertRoundTrip("1. [x] I am checked\n2. [ ] I am unchecked\n")
    }

    func testProgrammaticallyBuilt() {
        let doc = Document()
        let list = BulletList()
        let item = ListItem()
        let taskMarker = TaskListItemMarker(false)
        let para = Paragraph()
        let text = Text("I am a task")
        para.appendChild(text)
        item.appendChild(taskMarker)
        item.appendChild(para)
        list.appendChild(item)
        doc.appendChild(list)

        assertRenderedEquals(doc, "- [ ] I am a task\n")
    }

    private func assertRoundTrip(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(Self.renderer.render(Self.parser.parse(input)), input, file: file, line: line)
    }

    private func assertRenderedEquals(_ inputNode: Node, _ expectedOutput: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(Self.renderer.render(inputNode), expectedOutput, file: file, line: line)
    }
}
