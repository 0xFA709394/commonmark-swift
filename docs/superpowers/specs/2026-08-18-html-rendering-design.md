# HTML 解析渲染支持(内化 DTCoreText)设计

**日期:** 2026-08-18
**状态:** 已确认(用户逐节批准)

## 目标

让 `MarkdownView` 支持渲染 markdown 中的 HTML(HtmlBlock 块级与 HtmlInline 行内):
学习仓内 `DTCoreText/`(Swift 版,Cocoanetics)的 HTML 显示能力,把
`HTMLAttributedStringBuilder` 及其依赖代码**内化**进 CommonMark 与
CommonMarkUI(不带整个包、不加远程依赖),使 HTML 片段以富文本原生显示,
且 HTML 链接复用现有 `onLinkTap`/`linkDelegate` 回调。

## 已确认的关键决策

| 决策点 | 结论 |
|---|---|
| 集成方式 | 复制源码内化(保留版权头与 LICENSE),不引入远程包;`DTCoreText/` 目录保留在仓内供学习但 gitignore 不入库 |
| 代码落位 | HTML 解析器(源自 XMLKit)进 CommonMark 内部;builder 链(~50 文件)进 CommonMarkUI |
| 样式映射 | MarkdownStyle 基础样式(bodyFont 字族+字号、textColor、linkColor)作为 DTDefault* 选项传入;HTML/CSS 内样式仍优先 |
| HtmlInline | 段落/标题含 HtmlInline 时,把整段行内容序列化为 HTML 后统一交给 builder 构建 |
| 平台 | 维持 iOS-only(#if canImport(UIKit));macOS 下 CommonMarkUI 仍编译为空 |
| 图片/网络 | `<img>` 不做网络加载(延续非目标) |

## 架构

```
┌─ CommonMark(纯移植,新增内部能力,不新增公开产品)────────┐
│  internal 化的 HTML 解析器(源自 XMLKit,public 但        │
│  不作为公开 API 宣传,仅供 CommonMarkUI 跨模块使用):      │
│    HTMLParser.swift / HTMLParserDelegate.swift /        │
│    HTMLParserDelegateAdapter.swift / HTMLParserEvent.swift│
│  依赖:CommonMarkHTMLParserC(新内部 C target,不暴露)    │
│    HTMLParserBridge.c + 桥接头(源自 XMLKit CHTMLParser) │
│    Package.swift 加 linkerSettings linkedLibrary("xml2")│
└──────────────────────┬─────────────────────────────────┘
                       │ import CommonMark(解析器类型)
┌──────────────────────▼─────────────────────────────────┐
│ CommonMarkUI(iOS-only,#if canImport(UIKit))            │
│  内化 DTCoreText builder 链(约 50 文件,全部 internal):│
│    HTMLAttributedStringBuilder / HTMLElement 系列 /     │
│    CSSStylesheet / BuilderState(+Tables)/ CoreText 字体 │
│    与段落样式 / TextAttachment 系列 / DTTextList 系列   │
│    + default.css(SPM resource)                         │
│  AttributedStringRenderer 改造:                         │
│    visit(htmlBlock/htmlInline) → HTML 路径              │
│  新增内部类型 HtmlInlineSerializer(行内容 → HTML)       │
└─────────────────────────────────────────────────────────┘
```

- 不引入 XMLKit 的 CLibXML2 shim(Linux 专用);Apple SDK 自带 libxml2。
- 内化代码中 macOS 专属分支(NSColor/NSImage)随 UIKit 条件裁剪。
- Xcode 工程:`generate-xcodeproj.py` 增加 `CommonMarkHTMLParserC` target,CommonMark 依赖它;`default.css` 经同步目录自动带入。

## 渲染管线

### HtmlBlock(块级)

```
visit(_ htmlBlock: HtmlBlock)
  → HTMLAttributedStringBuilder(html: literal, options)
  → 生成的 NSAttributedString 追加进 output
  → 裁剪 builder 产物末尾多余换行,统一由 endBlock 收尾(段落间距)
```

### HtmlInline(行内)

在**段落/标题层级**检测:子孙中存在任何 HtmlInline 节点时走 HTML 路径,否则走现有原生路径(零行为变化)。

1. `HtmlInlineSerializer` 把整段行内容序列化为 HTML 字符串:
   - Text → HTML 转义文本;HtmlInline → 原样字面量
   - StrongEmphasis → `<strong>`,Emphasis → `<em>`
   - Strikethrough → `<s>`,Ins → `<u>`,Code → `<code>`
   - Link → `<a href="…">`(经 `linkURL` 校验,非法则不下发 href)
   - Image → alt 文本(占位语义与现状一致,不转 `<img>`)
   - Soft/HardLineBreak → `<br/>`
   - FootnoteReference 等扩展节点 → 回退为各自纯文本形式
2. 整段 HTML 送 builder,产物追加(行内强调样式由标签自然生效)。

### 样式映射 options

- `DTDefaultFontFamily` = style.bodyFont.familyName
- `DTDefaultFontSize` = style.bodyFont.pointSize
- `DTDefaultTextColor` = style.textColor
- `DTDefaultLinkColor` = style.linkColor(若无此常量则后处理统一上色)

### 链接回调

DTCoreText 的 `DTLinkAttribute = "NSLink"` 即系统 `.link` attribute,
MarkdownView 现有 `onLinkTap`/`linkDelegate` 对 HTML `<a>` 自然生效,无需适配。

### 其他行为约定

- `<img>`:不做网络加载;DTCoreText 本地/占位 attachment 原样呈现。
- 段落间距:HTML 片段**内部**的间距沿用 builder 自带 CSS 规则(不在片段内叠加 paragraphSpacing);片段作为整体在 markdown 文档中仍由 `endBlock` 统一收尾(与其他块级元素一致,追加段落间距)。
- 容错:builder init 失败(非法输入)→ 回退为纯文本原样显示(现状行为)。

## 工程改动清单

1. `Package.swift`:新增内部 target `CommonMarkHTMLParserC`(C,`linkedLibrary("xml2")`);`CommonMark` 依赖它;`CommonMarkUI` 加 resource `default.css`。
2. `Sources/CommonMarkHTMLParserC/`:`HTMLParserBridge.c` + 桥接头(源自 XMLKit CHTMLParser,258+56 行)。
3. `Sources/CommonMark/parser/html/`:XMLKit 4 个 Swift 文件(487 行),调整为 public。
4. `Sources/CommonMarkUI/html/`:DTCoreText builder 链 ~50 个 Swift 文件(去 public,保留原文件名与版权头)+ `default.css`。
5. `Sources/CommonMarkUI/AttributedStringRenderer.swift`:HTML 路径接入;新增 `HtmlInlineSerializer.swift`。
6. `etc/generate-xcodeproj.py`:TARGETS 增加 `CommonMarkHTMLParserC`(CommonMark 依赖更新);重新生成工程。
7. `Tests/CommonMarkUITests/`:HTML 渲染测试文件。
8. `Tests/CommonMarkTests/`:HTML 解析器冒烟测试(验证 C 桥接线:解析 `<b>x</b>` 产生正确事件序列)。
9. `.gitignore`:忽略 `DTCoreText/`。
10. `Demo/MarkdownDemo/Sources/Examples.swift`:新增"HTML 渲染"示例(块级 div/table 与行内混排)。

## 测试

TDD,iOS 模拟器跑(xcodebuild `-only-testing:CommonMarkUITests`):

- 行内混排:`a <b>bold</b> c` → "bold" 带 traitBold 且输出不含 `<b>`;`a **b** <i>x</i>` → 加粗/斜体同时生效。
- 块级:`<div><p>hello</p></div>` 无标签泄露;`<ul><li>` 列表符号;`<table>` 表格。
- 链接:`<a href="https://…">x</a>` → `.link` attribute 正确;`onLinkTap` 对 HTML 链接生效。
- 样式映射:无 CSS 时字体 = style.bodyFont、颜色 = style.textColor。
- 回退:无法解析的输入不崩溃、回退纯文本。
- 解析器冒烟(macOS 可跑):`<b>x</b>` 事件序列正确(startElement/characters/endElement)。
- 回归:既有 29 个 CommonMarkUITests 保持绿;`testHtmlInlineRenderedAsPlainText` 按新行为改写(标签不再原样显示)。

## 风险与对策

1. **内化闭包偏差**:粗估 57 文件,实际以编译驱动收敛(先拷 builder,按报错补依赖,剔除 HTMLWriter/Debug 等输出侧)。计划给出候选清单+收敛方法。
2. **iOS 编译适配**:macOS 分支裁剪;个别 API 按编译错误逐个适配。
3. **产物与样式栈冲突**:builder 产物追加后裁尾,再由段落逻辑统一收尾;行为以测试锁定。
4. **性能**:HTML 路径仅在含 HTML 时触发,demo 规模无压力。
5. **libxml2 链接**:Apple SDK 自带;若 Xcode 工程侧报链接错误,在该 target 生成配置补 `OTHER_LDFLAGS = -lxml2`。

## 非目标(本期不做)

- attributedString → HTML 输出(HTMLWriter 系列不带)
- CSS 自定义样式表注入 API
- 图片网络加载
- macOS 支持
- DTCoreText 的 UI 组件(AttributedTextView 等)
