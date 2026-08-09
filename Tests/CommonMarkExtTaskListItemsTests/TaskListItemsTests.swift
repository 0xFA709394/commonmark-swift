import XCTest
import CommonMark
import CommonMarkExtTaskListItems
import CommonMarkTestUtil

/// 移植自 commonmark-ext-task-list-items/.../TaskListItemsTest.java
final class TaskListItemsTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [TaskListItemsExtension.create()]
    private static let htmlChecked = "<input type=\"checkbox\" disabled=\"\" checked=\"\">"
    private static let htmlUnchecked = "<input type=\"checkbox\" disabled=\"\">"
    private static let parser = Parser.builder().extensions(extensions).build()
    private static let renderer = HtmlRenderer.builder().extensions(extensions).build()

    func testBaseCase() {
        assertRendering(
            "- [x] this is *done*\n",
            "<ul>\n<li>\(Self.htmlChecked) this is <em>done</em></li>\n</ul>\n")

        assertRendering(
            "- [ ] do this\n",
            "<ul>\n<li>\(Self.htmlUnchecked) do this</li>\n</ul>\n")

        assertRendering(
            "- [x] foo\n  - [ ] bar\n  - [x] baz\n- [ ] bim\n",
            """
            <ul>
            <li>\(Self.htmlChecked) foo
            <ul>
            <li>\(Self.htmlUnchecked) bar</li>
            <li>\(Self.htmlChecked) baz</li>
            </ul>
            </li>
            <li>\(Self.htmlUnchecked) bim</li>
            </ul>

            """)

        assertRendering(
            "*   [ ]   do this\n*   [ ]   and this\n",
            """
            <ul>
            <li>\(Self.htmlUnchecked) do this</li>
            <li>\(Self.htmlUnchecked) and this</li>
            </ul>

            """)

        assertRendering(
            "+ [x] one\n  - [ ] two\n    * [x] three\n",
            """
            <ul>
            <li>\(Self.htmlChecked) one
            <ul>
            <li>\(Self.htmlUnchecked) two
            <ul>
            <li>\(Self.htmlChecked) three</li>
            </ul>
            </li>
            </ul>
            </li>
            </ul>

            """)

        assertRendering(
            """
            TODO list
            ---------
            - [ ] first task
            - [x] second task
            - [ ] third task

            Let me know when you are finished
            """,
            """
            <h2>TODO list</h2>
            <ul>
            <li>\(Self.htmlUnchecked) first task</li>
            <li>\(Self.htmlChecked) second task</li>
            <li>\(Self.htmlUnchecked) third task</li>
            </ul>
            <p>Let me know when you are finished</p>

            """)
    }

    func testNotListItem() {
        assertRendering("[x] this is not a task\n", "<p>[x] this is not a task</p>\n")
        assertRendering(" [ ] this is not a task either\n", "<p>[ ] this is not a task either</p>\n")
    }

    func testNotValidTaskFormat() {
        assertRendering("- [x]no space\n", "<ul>\n<li>[x]no space</li>\n</ul>\n")
        assertRendering("- [O] is not a _task_\n", "<ul>\n<li>[O] is not a <em>task</em></li>\n</ul>\n")
        assertRendering("* [] neither is this\n", "<ul>\n<li>[] neither is this</li>\n</ul>\n")
        assertRendering(
            "* [  ] nor this\n* [XX] nor this\n",
            "<ul>\n<li>[  ] nor this</li>\n<li>[XX] nor this</li>\n</ul>\n")
        assertRendering("+ [x]] is not a task\n", "<ul>\n<li>[x]] is not a task</li>\n</ul>\n")
        assertRendering("- [x isn't\n", "<ul>\n<li>[x isn't</li>\n</ul>\n")
        assertRendering("- [[x is not\n", "<ul>\n<li>[[x is not</li>\n</ul>\n")
        assertRendering("- x] nope\n", "<ul>\n<li>x] nope</li>\n</ul>\n")
        assertRendering("- x]] no way\n", "<ul>\n<li>x]] no way</li>\n</ul>\n")
        assertRendering("+ (x) sorry no\n", "<ul>\n<li>(x) sorry no</li>\n</ul>\n")
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
