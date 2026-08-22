# Markdown 内嵌 HTML 混排渲染强化(第二轮)设计

**日期:** 2026-08-22
**状态:** 已确认(用户批准)
**关联:** 承接 2026-08-22-mixed-content-rendering-design.md(图片保留)

## 背景

第一轮探针修复了「混排段落图片丢失」。第二轮扩大探针覆盖面(`TempBrProbeTests`/`TempMixedProbe2Tests`)确认:inline HTML 包 markdown 强调、sup/sub、font/span 颜色、实体、换行(`<br>`→U+2028、硬换行→\n)、链接图、引用图、嵌套列表、多块夹 markdown、标题含图、alert 含 HTML 均正确。

确认两处新短板:

| 短板 | 现状 | 根因 |
|---|---|---|
| 表格单元格内联 HTML | `\| a <b>bold</b> \|` cell 字面显示标签,无加粗 | `renderInlineFragment`(表格 cell)直接 `visitChildren`,未走 `containsHtmlInline`→HTML 路径 |
| 脚注引用混排 | `text[^1] <b>x</b>` 中 `[^1]` 全号字面 | 序列化器把 `FootnoteReference` 输出为字面 `[^label]`;纯路径为上标小号 `[^N]`(0.7× 字号 + 基线偏移) |

## 目标

修复表格单元格内联 HTML 渲染 + 混排段落脚注引用上标化;为两类数据在 demo 增加渲染测试用例。

## 已确认的关键决策

| 修复 | 方案 |
|---|---|
| 表格 cell HTML | `renderInlineFragment` 加 `containsHtmlInline` 门控:含 HtmlInline 时走 `renderInlineContentAsHtml`(产物进 fragment output),否则维持 `visitChildren`。 |
| 脚注引用 | `HtmlInlineSerializer.serialize(childrenOf:)` 增加 `footnoteNumbers: [String: Int]` 参数(渲染器预扫描 `collectFootnotes` 已建映射);`FootnoteReference` 有编号 → `<sup>[^N]</sup>`,无编号 → 字面 `[^label]`(对齐纯路径回退)。 |
| 参数贯通 | `serialize(_:into:)`/`wrap(_:childrenOf:into:)` 递归贯通 footnoteNumbers;`renderInlineContentAsHtml` 传入 `self.footnoteNumbers`。 |
| 非目标 | 脚注定义位置(已统一文末渲染,不动);alert/嵌套列表/块内 markdown 等已正确项。 |

## 改动清单

1. **修改** `Sources/CommonMarkUI/AttributedStringRenderer.swift`:
   - `renderInlineFragment(_:)`:加 `containsHtmlInline(parent)` 门控 → `renderInlineContentAsHtml(parent)` 否则 `visitChildren(parent)`。
2. **修改** `Sources/CommonMarkUI/HtmlInlineSerializer.swift`:
   - `serialize(childrenOf:)` 加 `footnoteNumbers: [String: Int] = [:]` 参数;`serialize(_:into:)`/`wrap(...)` 贯通。
   - `FootnoteReference` 分支:`footnoteNumbers[label]` 有值 → `<sup>[^N]</sup>`;否则字面 `[^label]`。
   - `renderInlineContentAsHtml`(在 AttributedStringRenderer.swift)调用改为 `serialize(childrenOf: parent, footnoteNumbers: footnoteNumbers)`。
3. **修改** `MarkdownUIDemo/MarkdownUIDemoTests/MixedContentRenderTests.swift`(追加):
   - 表格 cell 内 `<b>bold</b>` → cell 富文本含加粗 run。
   - 混排段落 `text[^1] and <b>x</b>` + 脚注定义 → 引用 run 字号小于正文字号(上标化)。
   - 回归:库 103 + demo 23 全绿。

## 测试

TDD,demo 测试 target:
- 表格 cell HTML 渲染为富文本(加粗生效)。
- 脚注引用混排上标化(字号 < 正文)。

## 风险与对策

1. **fragment 内 HTML 路径的 output 状态**:`renderInlineFragment` 已交换 `output`/`attributeStack`/`pendingMarkerStart`,`renderInlineContentAsHtml` 的 `appendBuilderOutput` 写入 fragment output — 状态自洽。
2. **`<sup>` 语义**:default.css `sup {font-size:smaller; vertical-align:super}` → 小号 + 上标基线,对齐纯路径样式。
3. **footnoteNumbers 时序**:`renderResult` 先 `collectFootnotes` 后渲染,段落渲染时映射已就绪。
4. **表格 cell 尺寸**:`renderInlineContentAsHtml` 的 htmlOptions 用 `currentFont`(cell 上下文字体),`<b>` 等继承正确。

## 非目标

- 脚注定义渲染位置(已统一文末)
- 表格 cell 内块级 HTML(表格为行内片段,行内 HTML 足够)
- markdown 原生图片覆盖视图路径
