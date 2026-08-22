# Markdown 内嵌 HTML 混排渲染强化设计

**日期:** 2026-08-22
**状态:** 已确认(用户批准)

## 背景

markdown 段落/标题含任何 `HtmlInline` 时,整段经 `HtmlInlineSerializer` 序列化为 HTML 交内化 builder 统一渲染(`containsHtmlInline` 门控)。探针实测(`TempMixedProbeTests`)确认当前混排行为:

| 用例 | 现状 |
|---|---|
| 嵌套强调含 HTML / 标题含 HTML / 列表项 / 引用 / 链接含 HTML / code 标签字面量 / 删除线+u / 注释 / 实体 / 块内 markdown 不解析 | ✅ 均正确 |
| `![alt](url) and <b>bold</b>`(独立图/链接图/带尺寸图) | ⚠️ **图片退化为 alt 文本,图片丢失** |
| `text[^1] and <b>bold</b>` 脚注引用 | ⚠️ 退化为全号字面文本(纯路径为上标小号+链接) |

**核心短板:** 混排段落中 markdown 图片丢失 —— `HtmlInlineSerializer` 把 `Image` 节点序列化为 alt 文本(`serialize(childrenOf: image)`)。

## 目标

混排段落中 markdown 图片保留为真实图片(走 HTML 附件管线);为这类混排数据在 MarkdownUIDemo 增加渲染测试用例。

## 已确认的关键决策

| 决策点 | 结论 |
|---|---|
| 图片保留 | `HtmlInlineSerializer` 的 `Image` 分支输出 `<img src="URL" [width height]>`(复用既有 `AttributedStringRenderer.imageModel(for:)` 提取 URL/alt/尺寸)→ 混排段落图片转为 `ImageTextAttachment`,走 HTML 附件管线(#1 占位 + #2 远程加载)。 |
| 尺寸属性 | `{width= height=}`(ImageAttributes 为 Image 子节点)映射为 img 的 width/height 属性。 |
| 链接图 | `[![alt](img)](link)` → `<a href="link"><img ...></a>`(链接与图片都保留;`.link` 注入逻辑不覆盖已有 `<a>`)。 |
| 无 URL 图片 | 回退 alt 文本(现状退化行为)。 |
| 图片定位 | 混排段落内图片以 TextKit 附件行内呈现(非 markdown 原生路径的覆盖视图);>2 倍字号的大图经既有 flush 回调转块级。 |
| 脚注引用 | 本期非目标(编号依赖文档级 `footnoteNumbers` 映射,序列化器无状态,改动复杂、价值低)。 |
| 测试位置 | `MarkdownUIDemoTests` 新增混排渲染测试文件(与既有 `MarkdownViewHtmlTests` 同模式:MarkdownView 渲染 + 属性断言)。 |

## 改动清单

1. **修改** `Sources/CommonMarkUI/HtmlInlineSerializer.swift`:
   - `Image` 分支:`AttributedStringRenderer.imageModel(for: image)` 取 `url`/`width`/`height`;有 url → 输出 `<img src="..." [width height]>`;无 url → 回退 `serialize(childrenOf: image)`(alt 文本)。
   - 既有 `ImageAttributes` 分支(`break`)保持:尺寸已由 imageModel 吸收进 img 标签,不重复输出。
2. **新建** `MarkdownUIDemo/MarkdownUIDemoTests/MixedContentRenderTests.swift`(import CommonMark 单体模块,MarkdownView 渲染 + 属性枚举断言):
   - 混排段落图片保留为 attachment(`![alt](url){width=100 height=50} <b>x</b>` → 含 attachment 且尺寸 100×50)。
   - 链接图保留链接(`[![alt](img)](https://a.com) <b>x</b>` → attachment run 带 `.link`)。
   - 无 URL 图片退化 alt(`![alt]() <b>x</b>` → 文本含 "alt",无 attachment)。
   - 嵌套强调含 HTML 全加粗(`**a <b>b</b>**` → 全段 traitBold)。
   - code 标签字面量(`` `<b>x</b>` `` → 文本含 `<b>x</b>`,等宽,无加粗)。
   - 回归:库 103 + demo 18 全绿。

## 测试

TDD,demo 测试 target(CocoaPods,iOS 模拟器 iPhone 17 Pro):
- 图片在混排段落保留为 attachment 且尺寸/链接正确。
- 无 URL 退化 alt。
- 嵌套强调/code 字面量等行为锁定。

## 风险与对策

1. **img src 转义**:URL 经 `escape()` 处理特殊字符(`&`→`&amp;` 等),与既有 Link 分支一致。
2. **本地/远程**:`src` 相对路径经 `NSBaseURLDocumentOption`(主 bundle)解析;远程 https 走 #2 异步加载;本地走 fileURL。均已被 #1/#2 覆盖。
3. **大图 flush**:既有 `flushTallAttachments` 回调把 >2 倍字号的行内附件转块级 — 混排段落大图自然块级化,不撑破行。
4. **ImageAttributes 重复**:imageModel 已读子节点尺寸;`ImageAttributes` 分支保持 `break` 不再单独输出,避免尺寸重复。

## 非目标

- 脚注引用上标化(后续)
- markdown 原生图片路径改动(覆盖视图,不动)
- 块级 HTML 内 markdown 解析(commonmark 语义:块内原文,保持现状)
- XCUITest UI 自动化(本库测试为 MarkdownView 渲染断言)
