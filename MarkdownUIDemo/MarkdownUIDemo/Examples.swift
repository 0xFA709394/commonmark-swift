/// 示例 markdown 常量。
enum Examples {
    static let all: [(title: String, markdown: String)] = [
        ("标题与强调", """
        # 一级标题
        ## 二级标题
        ### 三级标题
        正文 **粗体** *斜体* ***粗斜体*** `行内代码`。
        """),
        ("列表", """
        - 无序项一
        - 无序项二
          - 嵌套项
        1. 有序项一
        2. 有序项二
        """),
        ("任务清单", """
        - [x] 已完成事项
        - [ ] 待办事项
        - [ ] 再一条待办
        """),
        ("代码", """
        行内 `let a = 1` 示例。

        ```swift
        func hello() {
            print("Hello, Markdown!")
        }
        ```
        """),
        ("引用与分隔线", """
        > 引用第一段。
        > 引用第二段。

        上文与下文之间有一条分隔线:

        ---
        """),
        ("表格", """
        | 名称 | 价格 | 备注 |
        |:-----|-----:|:-----|
        | 苹果 | 3.5 | **特价** |
        | 香蕉 | 2.0 | `进口` |
        | 樱桃 | 12.0 | [详情](https://example.com) |
        """),
        ("图片", """
        带尺寸属性的图片:

        ![指定尺寸](https://picsum.photos/400/200){width=200 height=100}

        自适应宽度图片:

        ![自适应](https://picsum.photos/600/300)

        加载失败的图片(可点击重试):

        ![本地不存在](missing.png)
        """),
        ("Alerts", """
        > [!NOTE]
        > 这是一条提示。

        > [!WARNING]
        > 这是一条警告。
        """),
        ("删除线与下划线", """
        ~~已删除的内容~~ 与 ++新插入的内容++。
        """),
        ("链接", """
        [CommonMark 官网](https://commonmark.org) 与自动链接 www.example.com。
        """),
        ("HTML 混排", """
        行内混排:**markdown 粗体** 与 <b>HTML 粗体</b>、<i>斜体</i>、<u>下划线</u>。

        带 <a href="https://example.com">HTML 链接</a> 与 [markdown 链接](https://example.com)。

        <font color="red">红色文字</font> 与 <code>inline code</code>。

        <div>
        <h3>HTML 块级标题</h3>
        <ul>
        <li>第一项</li>
        <li>第二项</li>
        </ul>
        <table border="1">
        <tr><th>名称</th><th>数量</th></tr>
        <tr><td>苹果</td><td>3</td></tr>
        <tr><td>香蕉</td><td>5</td></tr>
        </table>
        </div>

        后续 markdown 段落**正常**渲染。
        """),
        ("脚注", """
        这是一段带脚注的文字[^note]。

        [^note]: 脚注内容在文末显示。
        """),
        ("混合长文", """
        # 混合示例

        一段包含 **粗体**、[链接](https://example.com) 和 `代码` 的正文。

        > [!TIP]
        > 提示块里也可以有 **强调**。

        | 列 A | 列 B |
        |-----|-----|
        | 1 | 2 |

        - [x] 任务一
        - [ ] 任务二

        ```swift
        let markdown = "Hello"
        ```

        结尾带脚注[^1]。

        [^1]: 混合示例的脚注。
        """),
    ]
}
