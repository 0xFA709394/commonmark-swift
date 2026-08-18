# DTCoreText HTML UI demo 移植设计

**日期:** 2026-08-18
**状态:** 已确认(用户批准)

## 目标

把 DTCoreText 自带 HTML UI demo(Snippets.plist 27 个 HTML 示例 + 列表/详情两页)移植到 MarkdownUIDemo(CocoaPods demo app),验证并展示内化 DTCoreText 的 HTML 渲染能力。

## 已确认的关键决策

| 决策点 | 结论 |
|---|---|
| 渲染入口 | `MarkdownView` 新增 `@objc public var html: String`(直接经内化 builder 渲染,样式映射同 markdown;markdown/html 后写生效) |
| 移植范围 | Snippets.plist 27 条全量 + `DTCoreText/Demo/Resources/` 全部资源 |
| 页面形态 | 列表页(cell 内嵌非滚动 MarkdownView 渲染 HTML 描述)+ 详情页(全屏 MarkdownView 渲染完整 html 文件) |
| 不做 | Ranges/Chars/HTML 源码调试视图、About、AutoLayout demo、视频播放、自定义子视图(占位处理)、字体注册代码 |

## 改动清单

1. `Sources/CommonMarkUI/MarkdownView.swift`:新增 `html` 属性(setter 经 `HTMLAttributedStringBuilder` + `htmlOptions()` 渲染;与 markdown 相互独立、后写覆盖前者的显示)。
2. `MarkdownUIDemo/MarkdownUIDemo/HtmlSnippets/`:拷贝 DTCoreText/Demo/Resources 全部资源(synchronized group 自动入 target)。
3. `MarkdownUIDemo/MarkdownUIDemo/HtmlSnippetsViewController.swift`:读 Snippets.plist;cell 内嵌非滚动 MarkdownView 渲染 Description(HTML),点击 push 详情。
4. `MarkdownUIDemo/MarkdownUIDemo/HtmlSnippetDetailViewController.swift`:全屏 MarkdownView,html = 对应 html 文件内容;链接点击走默认行为。
5. `ExampleListViewController`:新增 "DTCoreText HTML 示例" 入口行。
6. `MarkdownUIDemoTests/MarkdownViewHtmlPropertyTests.swift`:html 属性渲染 `<b>`/链接 attribute/样式映射/markdown 与 html 后写语义。

## 测试

- 新增 4-5 个 `html` 属性单元测试(demo 测试 target,iOS 模拟器)。
- 回归:库 CommonMarkUITests 80 + demo MarkdownUIDemoTests 全绿。

## 非目标

- DTCoreText 的 DTAttributedTextView/LazyImageView/LinkButton 等 UI 组件
- Snippets 中视频、自定义子视图附件的真实内容(占位呈现)
- macOS 支持
