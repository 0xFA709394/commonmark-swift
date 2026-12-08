# commonmark-swift 架构文档

## 1. 项目概述

commonmark-swift 是 [commonmark-java](https://github.com/commonmark/commonmark-java) 的 Swift 移植(大量源文件头注释标有"移植自 org.commonmark.xxx"及偏差说明),提供 **CommonMark 规范的 Markdown 解析、多种后端渲染,以及 UIKit 富文本渲染** 能力。

关键定性:

- Markdown → AST 的解析是**纯 Swift 实现**,与 C 库 cmark 无关。
- `CommonMarkHTMLParserC` 并非 cmark,而是 **libxml2 HTML SAX 解析器的 C 桥接**,仅服务于 HTML 片段解析(供 UI 层把 inline HTML 渲染为 NSAttributedString),不参与 Markdown 语法解析。
- `CommonMarkUI` 是**纯 UIKit / TextKit 实现**(`MarkdownView` 是 `UITextView` 子类,产物为 `NSAttributedString`),不是 SwiftUI;Swift / Objective-C 双可用。

平台要求:macOS 13+ / iOS 16+(SPM,swift-tools 5.9)。

## 2. 模块总览与依赖关系

```
                      CommonMarkHTMLParserC  (C: libxml2 SAX 桥, linkerSettings: xml2)
                                ▲
                              CommonMark  (核心: AST + 解析 + 渲染 + entities.txt)
                                ▲
   ┌────────┬────────┬─────────┼─────────┬─────────┬─────────┬─────────┐
   │        │        │         │         │         │         │         │
 Autolink Footnotes GFMAlerts GFMStrike- GFMTables Heading-  ImageAttr Ins │ ...(共 10 个扩展
   │        │        │         through   │         Anchor    ibutes    │   target, 彼此零依赖)
   └────────┴────┬───┴─────────┴─────────┴─────────┴─────────┴─────────┘
                 ▼
           CommonMarkUI  (UIKit 渲染: 依赖 CommonMark + 全部 10 个扩展, 资源 default.css)

  CommonMarkTestUtil  (测试工具: 依赖 CommonMark, 被全部 12 个 test target 依赖)
```

SPM products 共 13 个 library(`Package.swift`);CocoaPods 侧由 `commonmark-swift.podspec` 提供,其中 `UI` subspec 对应 `CommonMarkUI`,所有 subspec 统一编译进单一 `CommonMark` 模块(demo app 因此 `import CommonMark`)。

| Target | 职责 |
|---|---|
| `CommonMarkHTMLParserC` | libxml2 HTML SAX → C 函数指针桥;modulemap 刻意不暴露 libxml2 头(规避 Linux 上 ICU 头与 Swift Foundation 的冲突) |
| `CommonMark` | 核心库:AST 节点、两阶段解析器、Html/TextContent/Markdown 三个渲染器、`HTMLParser`(libxml2 Swift 封装)、扩展点协议 |
| `CommonMarkExt*`(10 个) | 各自独立的语法扩展,仅依赖 `CommonMark` |
| `CommonMarkUI` | `MarkdownView`(UITextView 子类)+ AST→NSAttributedString 渲染 + 内化 DTCoreText/CMKCoreText HTML 管线 |
| `CommonMarkTestUtil` | spec.txt 解析器、渲染断言、AST 查找工具 |

## 3. 核心 CommonMark 模块

### 3.1 源码布局

```
Sources/CommonMark/
├── Parser/               # 公共解析 API
│   ├── Parser.swift      # Parser + Parser.Builder + ParserExtension 协议
│   ├── Block/            # BlockParser/BlockParserFactory/BlockStart/BlockContinue/ParserState 等
│   ├── Beta/             # 新 inline API: InlineContentParser(Factory)/LinkProcessor/Scanner/Position
│   ├── Delimiter/        # DelimiterProcessor / DelimiterRun
│   └── html/             # HTMLParser: libxml2 的 Swift 封装(AsyncStream<HTMLParserEvent>)
├── Node/                 # AST: Node/Block/Document 及各节点 + Visitor/AbstractVisitor/SourceSpan(s)
├── Renderer/
│   ├── Html/             # HtmlRenderer + CoreHtmlNodeRenderer + HtmlWriter + AttributeProvider + UrlSanitizer
│   ├── Text/             # TextContentRenderer(纯文本)
│   └── Markdown/         # MarkdownRenderer(AST 回写 Markdown, round-trip)
├── Internal/             # 非公共实现
│   ├── DocumentParser.swift      # 块解析主循环
│   ├── InlineParserImpl.swift    # 行内解析主循环(约 1100 行)
│   ├── *Parser.swift             # 各内置 block 解析器(HtmlBlockParser 用 NSRegularExpression, 不用 libxml2)
│   ├── Inline/                   # Backslash/Backticks/Entity/Autolink/HtmlInline/强调分隔符等内置 inline 解析器
│   └── Util/                     # Escaping/Html5Entities/LinkScanner/Parsing 等
├── Text/                 # UTF-16 索引工具(对齐 Java String 语义)等
├── Extension.swift       # 根扩展协议(空协议)
└── Resources/entities.txt  # WHATWG HTML5 命名字符实体表(2126 条, 惰性加载, inline 阶段解码 &amp; 等)
```

### 3.2 AST 节点继承体系

```
Node (open class)
├── Block (block 的父节点必须是 Block, precondition 校验)
│   ├── Document                     # AST 根
│   ├── BlockQuote / Paragraph / Heading / ThematicBreak
│   ├── FencedCodeBlock / IndentedCodeBlock / HtmlBlock
│   ├── ListBlock (tight)
│   │   ├── BulletList (marker)
│   │   └── OrderedList (markerDelimiter, startNumber)
│   ├── ListItem
│   ├── LinkReferenceDefinition (label/destination/title)
│   └── CustomBlock                  # 扩展自定义 block 基类
└── Inline 节点(直接继承 Node)
    ├── Text / Code / SoftLineBreak / HardLineBreak / HtmlInline
    ├── Emphasis / StrongEmphasis    # 遵循 Delimited 协议
    ├── Link / Image                 # destination/title
    └── CustomNode                   # 扩展自定义 inline 基类
```

要点:

- `Node` 持有 `firstChild/lastChild/next` **强引用**、`parent/previous` **weak 引用**,避免循环引用;`deinit` 用显式栈迭代拆链,防病态深/宽树递归栈溢出。
- 每个节点重写 `accept(_:)` 实现双分派;`sourceSpans: [SourceSpan]` 支持源位置追踪(`includeSourceSpans` 选项控制)。
- `DefinitionMap<D>`(保序)存放链接引用定义,inline 阶段经 `InlineParserContext.definition(of:for:)` 查询。

### 3.3 解析流程(两阶段)

入口:`Parser { configuration in ... }` 或 `Parser(configuration:)` → `parser.parse(input:) -> Node`(旧 `Parser.builder()` 保留为 deprecated 转发)。`Parser` 线程安全,每次 parse 新建 `DocumentParser`。

```
Markdown 文本
  │
  ▼ DocumentParser.parse (Internal/DocumentParser.swift)
┌─ 第一阶段: 逐行 Block 解析 ──────────────────────────────┐
│ 切行 → 对已打开 block 依次 continueParsing 判断延续        │
│ → 未匹配则遍历 blockParserFactories.start                  │
│   (自定义工厂在前, 核心 7 个工厂在后 → 扩展可覆盖核心语法)   │
│ → 文本行 addLine 存入活动 parser                            │
│ maxOpenBlockParsers 限制打开块数防 DoS                      │
└──────────────────────────────────────────────────────────┘
  │ finalizeAndProcess: 关闭全部块, 期间收集链接引用定义到 Definitions
  ▼
┌─ 第二阶段: Inline 解析 ──────────────────────────────────┐
│ InlineParserImpl.parse 主循环:                             │
│  · 特判 [ ] (括号栈 Bracket)、\n、link markers (如 !、^)  │
│  · 按 specialCharacters 分发给 InlineContentParser         │
│    (自定义优先; 内置: \ ` 实体 autolink HTML inline)        │
│  · DelimiterProcessor 处理 * _ (冲突时 StaggeredDelimiter  │
│    Processor 按最小长度错开)                                │
│  · 结束: processDelimiters 匹配强调、mergeChildTextNodes、  │
│    tearDownBracketStack; maxInlineNesting 限制嵌套防 DoS    │
└──────────────────────────────────────────────────────────┘
  │ PostProcessor 逐个运行(可改写 AST)
  ▼
Document AST
```

### 3.4 Visitor 与渲染机制

- **Visitor(双分派)**:`Node/Visitor.swift` 协议含每种节点一个 `visit(_:)` 重载;协议扩展提供默认实现(遍历子节点 `visitChildren`),实现者只需覆盖关心的方法。`AbstractVisitor` 为 Java 风格 open class 入口。
- **Renderer 协议体系**:三个内置渲染器结构一致(协议 + Builder + 工厂注册表):
  - `HtmlRenderer`:选项 `softbreak`/`escapeHtml`/`percentEncodeUrls`/`sanitizeUrls`(`UrlSanitizer`)/`omitSingleParagraphP`;支持 `attributeProviderFactory`(运行时改标签属性)与 `nodeRendererFactory`。
  - `TextContentRenderer`:纯文本输出,可配 `lineBreakRendering`。
  - `MarkdownRenderer`:AST 回写 Markdown,聚合各工厂 `specialCharacters` 用于转义。
- **路由机制**:`Internal/Renderer/NodeRendererMap.swift` 按 `ObjectIdentifier(节点类型)` 分发,**先注册者胜**,`CoreHtmlNodeRenderer`(覆盖全部 20 个核心节点)兜底追加在最后。`NodeRenderer` 协议含 `nodeTypes` / `render(_:)` / 可选 `beforeRoot`/`afterRoot`(如脚注末尾输出)。

### 3.5 HTMLParser(libxml2 封装)

- `Sources/CommonMarkHTMLParserC/HTMLParserBridge.c`:把 libxml2 `htmlCreatePushParserCtxt` + SAX 回调桥接为 C 函数指针结构 `htmlparser_sax_callbacks`,上下文携带 Swift 对象(`Unmanaged<HTMLParserRunContext>`);派生自 XMLKit 的 DTHTMLParser(MIT)。
- Swift 侧 `Parser/html/HTMLParser.swift` 提供现代 API:`parseEvents() -> AsyncStream<HTMLParserEvent>`、`HTMLParserDelegate`(NSXMLParser 风格)、`abortParsing()`、行列号查询。
- 实际消费者是 `CommonMarkUI/html/HTMLAttributedStringBuilder.swift`。
- 注意:Markdown 自身的 `HtmlBlockParser` 用 NSRegularExpression 识别 7 类 HTML 块,与 libxml2 无关。

### 3.6 扩展点机制

空协议 `Extension` 作为统一句柄,各 Builder 的 `extensions([any Extension])` 按条件向下转型分发:

| 扩展协议 | 方法 | 说明 |
|---|---|---|
| `ParserExtension` | `extend(parserBuilder:)` | 注入解析端钩子 |
| `HtmlRendererExtension` | `extend(rendererBuilder:)` | 注入 HTML 渲染 |
| `TextContentRendererExtension` | `extend(rendererBuilder:)` | 注入纯文本渲染 |
| `MarkdownRendererExtension` | `extend(rendererBuilder:)` | 注入 Markdown 回写 |

一个扩展类可同时遵循多个协议。`Parser.Builder` 提供的解析端钩子:

- `customBlockParserFactory` — block 级语法扩展(自定义工厂排在核心之前,可覆盖核心语法)
- `customInlineContentParserFactory` — inline 内容解析器(beta API)
- `customDelimiterProcessor` — inline 定界符(同一字符重复注册 precondition 失败)
- `linkProcessor` / `linkMarker` — 拦截 `[...]` 链接解析、注册额外起始标记(如脚注 `^`)
- `postProcessor` — 解析完成后遍历/改写 AST
- `inlineParserFactory` — 整体替换行内解析器
- `enabledBlockTypes` — 启用的 block 语法子集

### 3.7 基本用法

```swift
// 解析
let parser = Parser { configuration in
    configuration.extensions = [TablesExtension(), StrikethroughExtension()]
}
let document = parser.parse("# heading 1\n\nnot a heading")

// 渲染 HTML
let html = HtmlRenderer { configuration in
    configuration.escapeHtml = true
    configuration.extensions = [...]
}
.render(document)
```

AST 手工遍历:`document.firstChild` / `node.next` 下钻,或 `Visitor`/`Nodes.between(start:end:)`。

## 4. 扩展模块详解(10 个)

通用文件组织规律:**public 节点类**(`CustomNode`/`CustomBlock` 子类,多在模块根目录)+ **`internal/` 实现类** + **`XXXExtension` 入口(含可选 Builder)**;三种渲染后端通常共享一个抽象 `XXXNodeRenderer` 基类。

### 4.1 按扩展机制分类

| 机制 | 模块 |
|---|---|
| block 解析扩展(`customBlockParserFactory`) | Footnotes、GFMAlerts、GFMTables、YAMLFrontMatter |
| inline 定界符扩展(`customDelimiterProcessor`) | GFMStrikethrough、Ins、ImageAttributes |
| inline 链接拦截(`linkProcessor` + `linkMarker`) | Footnotes |
| AST 后处理(`postProcessor`) | Autolink、TaskListItems |
| NodeRenderer 渲染扩展 | Footnotes、GFMAlerts、GFMStrikethrough、GFMTables、Ins、TaskListItems、YAMLFrontMatter |
| AttributeProvider 渲染扩展 | HeadingAnchor、ImageAttributes |
| 纯解析(产出核心节点, 无渲染扩展) | Autolink(产出普通 `Link`) |
| 纯渲染(无解析扩展) | HeadingAnchor |

### 4.2 各模块速览

| 模块 | 语法 | 实现要点 | 关键类型 |
|---|---|---|---|
| **ExtAutolink** | 裸 URL / `www.` / Email 自动转链接 | PostProcessor + Visitor 遍历 `Text` 做 linkify 拆分替换;内嵌移植自 `org.nibor.autolink` 的扫描器库(UrlScanner/WwwScanner/EmailScanner);`linkTypes` 可配置 | `AutolinkExtension`、`AutolinkPostProcessor` |
| **ExtFootnotes** | `text[^label]` + `[^label]: 定义`;可选 inline 脚注 `^[...]` | 机制最全:BlockParser 注册定义进 `DefinitionMap`、LinkProcessor 替换引用/wrap、`FootnoteHtmlNodeRenderer` 在 `afterRoot` 按引用顺序编号输出 `<section class="footnotes">`(支持嵌套、回链);`inlineFootnotes(true)` 时注册 `linkMarker("^")` | `FootnoteDefinition`/`FootnoteReference`/`InlineFootnote` |
| **ExtGFMAlerts** | `> [!NOTE]` 等 5 类(可自定义类型/标题) | BlockParser 正则匹配标记;两种启动:行首 `>` 新建、或"提升"无子节点的 BlockQuote;自定义标题在独立 scope 内联解析(隔离 delimiter 作用域);渲染为 `div.markdown-alert.markdown-alert-{type}` | `Alert: CustomBlock`、`AlertTitle` |
| **ExtGFMStrikethrough** | `~x~` / `~~x~~` → `<del>` | DelimiterProcessor(`~`,开合 run 长度相等且 ≤2);与其他占用单 `~` 的扩展冲突时须 `requireTwoTildes(true)` | `Strikethrough: CustomNode, Delimited` |
| **ExtGFMTables** | GFM 管道表格 | BlockParser 检测"表头 + delimiter 行",行收集后在 `parseInlines` 中 split 构建 Head/Body/Row/Cell;`maxCells` 上限(默认 1,000,000)防 DoS;cell 支持 `alignment` 与 Pandoc 风格 `width` | `TableBlock`/`TableHead`/`TableBody`/`TableRow`/`TableCell` |
| **ExtHeadingAnchor** | 无语法;HTML 渲染为 `h1~h6` 生成 `id` | 纯 AttributeProvider:`TextCollector` 收集标题文本 → `IdGenerator`(小写、空格→`-`、重复追加 `-1` 去重、prefix/suffix) | `HeadingAnchorExtension`、`IdGenerator` |
| **ExtImageAttributes** | `![alt](src){width=100 height=50}` | DelimiterProcessor(`{`/`}`,仅前一节点为 `Image` 且属性白名单 width/height 时生效)+ AttributeProvider 把键值提升进 `<img>` 后 unlink | `ImageAttributes: CustomNode, Delimited` |
| **ExtIns** | `++inserted++` → `<ins>` | 与 Strikethrough 同构:DelimiterProcessor(`+`,minLength 2,恰好消耗 2 个定界符) | `Ins: CustomNode, Delimited` |
| **ExtTaskListItems** | `- [x] done` / `- [ ] todo` | PostProcessor 重写 `visit(ListItem)`:正则匹配首段首个 Text,prepend `TaskListItemMarker` 并裁剪 Text;HTML 渲染为 `<input type="checkbox" disabled>` | `TaskListItemMarker(isChecked)` |
| **ExtYAMLFrontMatter** | 文档头部 `---` … `---`/`...` 元数据块 | BlockParser 仅在 Document 首行启动;可插拔 `FrontMatterParser` 策略:`YamlSubsetParser`(默认,正则解析 key/value/列表/块字面量)或 `RawContentParser`(存原文);仅 Markdown round-trip 输出,HTML 不含 front matter | `YamlFrontMatterBlock`/`YamlFrontMatterNode`、`YamlFrontMatterVisitor.readData` |

### 4.3 冲突说明

所有扩展彼此零依赖,唯一潜在冲突在运行时注册层面:同一 delimiter 字符注册两个 processor 会在构建 Parser 时 precondition 失败(如单 `~` 被删除线与 subscript 方言同时占用,见 Strikethrough 的 `requireTwoTildes`)。

## 5. CommonMarkUI 渲染层

### 5.1 定位与入口

纯 UIKit / TextKit 实现(整个 target 以 `#if canImport(UIKit)` 包裹),`@objc` 支持 OC 调用。入口 `MarkdownView: UITextView`(`Sources/CommonMarkUI/MarkdownView.swift`):

| API | 说明 |
|---|---|
| `markdown: String` | 设置即同步解析 + 渲染 |
| `html: String` | 直接渲染 HTML;与 `markdown` 独立,后写生效 |
| `style: MarkdownStyle` | 样式注入(默认 `.defaultStyle`),设置即重渲染 |
| `rendersAsynchronously` | 异步渲染开关(`Task.detached` + 代际守卫 `renderGeneration` 丢弃过期结果) |
| `onLinkTap` / `linkDelegate` | 链接拦截(Swift / OC) |
| `imageLoader: MarkdownImageLoader` | 图片加载器,默认 `URLSessionImageLoader`(NSCache + 并发合并),可换 Kingfisher/SDWebImage |
| `tableViewProvider` / `imageViewProvider` / `embeddedDelegate` | 自定义嵌入视图工厂 |
| `onImageTap` | 图片点击(url, altText) |
| `renderedTableModels` | 当前渲染的表格模型(文档顺序) |

内置长按手势实现链接触摸高亮(命中 `.link` run 换高亮色);`layoutSubviews` 中检测宽度变化超过 0.5pt 则整篇重渲染(重建附件宽度与表格列宽)。

### 5.2 双路径渲染架构

```
                 MarkdownView (UITextView)
                 ├─ markdown ─→ Parser(静态注册 10 个扩展) ─→ Document AST
                 │                                            │
                 │        ┌── 纯行内段落 ────────────────────▶ AttributedStringRenderer
                 │        │                                   │  (AbstractVisitor 子类)
                 │        ├── 段落/标题含 HtmlInline ─→ HtmlInlineSerializer → HTML 片段 ─┐
                 │        └── HtmlBlock ──────────────────────────────────────────────────┤
                 ├─ html ─────────────────────────────────────────────────────────────────┤
                 │                                                                      ▼
                 │                    HTMLAttributedStringBuilder(内化 CMKCoreText/DTCoreText)
                 │                    libxml2 事件流 → HTMLElement 树 → flush
                 │                    + default.css(CSSStylesheet 单例)
                 │                    + MarkdownStyle → options(字体/颜色注入)
                 │                                                                      │
                 │                      NSAttributedString + TextAttachment 附件 ──────────┘
                 │                              │
                 │        ┌─────────────────────┴──────────────────────┐
                 │   嵌入式(markdown 路径)                       行内附件(HTML 路径)
                 │   EmbeddedTextAttachment(UUID 占位)         ImageTextAttachment 等
                 │        │                                           │
                 │   EmbeddedViewManager                         HTMLRemoteImageLoader
                 │   (安装/几何定位/尺寸回填)                    (MarkdownImageLoader 异步回填)
                 │        │
                 │   MarkdownTableView / MarkdownImageView(或自定义工厂)
                 └─ 交互: onLinkTap / linkDelegate / onImageTap / embeddedDelegate
```

### 5.3 路径 A:原生 Markdown 路径(AttributedStringRenderer)

`AttributedStringRenderer`(继承 `AbstractVisitor`)把 AST 渲染为 `MarkdownRenderResult{NSAttributedString + [EmbeddedContent]}`:

- **属性栈**:`attributeStack` push/pop;粗/斜体经 `UIFontDescriptor.symbolicTraits` 叠加,支持嵌套。
- **块级模型**:`blockStart()/endBlock()` 统一施加 `NSMutableParagraphStyle`(lineSpacing/paragraphSpacing/headIndent);`blockIndent = 列表深度×20 + 引用深度×quoteIndent`。
- **列表**:`listStack` 维护有序序号;`pendingMarkerStart` 保证 marker 前缀被段落样式覆盖。
- **脚注两遍渲染**:先 `FootnoteCollector` 按文档顺序编号,引用处渲染为小号上标,文末统一输出定义。
- **嵌入内容**:`appendEmbedded(_:)` 在文本中插入只带 UUID 的 `EmbeddedTextAttachment`(bounds 即占位区域),登记 `EmbeddedContent(.table/.image)`。

### 5.4 嵌入视图机制(EmbeddedViewManager)

1. `install`:枚举 textStorage 中全部附件建立 contentID→NSRange 映射 → 工厂创建视图(优先级:Swift 闭包 → OC delegate → 内置 `MarkdownTableView`/`MarkdownImageView`)→ `addSubview`。
2. `syncAttachmentSizes`:经 `EmbeddedViewSizing` 协议(`preferredHeight(forWidth:)` + `onSizeChange`)把视图期望高度写回附件 bounds,使 glyph/layout 局部失效重排。
3. `layoutViews`:按 `layoutManager.boundingRect(forGlyphRange:)` 将视图 frame 精确定位到附件字符矩形。

### 5.5 路径 B:HTML 路径(内化 CMKCoreText)

`html/` 子目录是 DTCoreText 的内化 Swift 移植(文件头注明 Oliver Drobnik 2011–2012 版权、2026 年 Swift 迁移):

- `HTMLAttributedStringBuilder`:async actor `BuilderState` 逐事件消费 `HTMLParser.parseEvents()`(复用核心模块的 libxml2 封装)→ `HTMLElement` 工厂按 tag 分发子类 → flush 为 NSAttributedString。
- 表格:`BuilderState+Tables.swift` 的 `TableBuildContext` 栈 + `TextTable/TextTableBlock`(镜像 NSTextTable 的表格模型)。
- 附件:图片/视频/iframe/object 各有 `TextAttachment` 子类簇;`HTMLRemoteImageLoader` 枚举远程 `ImageTextAttachment` 异步加载后就地更新;`HTMLAttachmentLinkInjector` 给附件 run 注入 `.link` 接通点击;`MarkdownView.flushTallAttachments` 把过高的行内附件改写为块级。

### 5.6 样式(MarkdownStyle)

无 theme 协议,`MarkdownStyle`(`@objc` NSObject,约 20 个属性)即主题:`bodyFont`、`headingFonts[6]`(默认 largeTitle…subheadline 阶梯)、`textColor/secondaryTextColor/linkColor/linkHighlightColor`、`codeFont/codeBackgroundColor`、`quoteBarColor/quoteIndent`、`paragraphSpacing/lineSpacing`、表格五项(边框色/宽、cell padding、表头底色)、图片五项(占位色、圆角、占位高、maxImageHeight、checkbox 图)。两条路径统一映射为 builder 选项(`CMKDefaultFontFamily/FontSize/TextColor/LinkColor` 等 + `NSBaseURLDocumentOption` 使相对路径 `<img>` 可解析)。

### 5.7 default.css

`Sources/CommonMarkUI/default.css`(297 行,标注"styles come from Safari"):HTML 路径的内置默认样式表,定义各标签基础排版(display 模型、margin/padding、字体、标题字号阶梯、链接色、列表 marker 嵌套规则、`mark` 高亮)。由 `CSSStylesheet.defaultStyleSheet()` 惰性单例加载(SPM 从 `Bundle.module`),每次解析 copy 一份,可用选项 `CMKDefaultStyleSheet` 合并自定义样式覆盖。

### 5.8 各扩展在 UI 层的渲染

| 扩展 | UI 渲染 |
|---|---|
| GFM 表格 | `tableModel(for:)` 逐 cell 富文本 → `appendEmbedded(.table)` → 原生 `MarkdownTableView`(UIScrollView+网格,两遍布局,表头加粗+底色,单元格内 `LinkLabel` 支持链接);HTML `<table>` 走 TextTable 管线 |
| 图片 + ImageAttributes | 块级图片 → `MarkdownImageView` 状态机(placeholder→loading→loaded/failed,属性尺寸 > 宽高比自适应 > 占位高,失败显示 alt+点击重试);混排段落保留 `<img>` 走附件管线;表格 cell 内退化为 alt 文本 |
| GFM Alerts | 五色映射(NOTE 蓝/TIP 绿/IMPORTANT 紫/WARNING 橙/CAUTION 红),标题加粗着色,正文按引用块样式渲染 |
| 任务列表 | 自定义 checkbox 图(style.checkboxChecked/UncheckedImage)或 ☑/☐ 字符 |
| 脚注 | 引用处小号上标 `[^n]` + baselineOffset,定义统一文末渲染 |
| Strikethrough / Ins | `.strikethroughStyle` / `.underlineStyle` 属性 |
| HeadingAnchor | 注册进 parser;UI 层无独立视觉处理 |
| YAMLFrontMatter | 不渲染 |
| Autolink | 产出普通 Link,复用 `.link` 渲染 |

## 6. 测试体系

### 6.1 CommonMarkTestUtil

| 文件 | 能力 |
|---|---|
| `ExampleReader.swift` | **spec.txt 格式解析器**(CommonMark 官方 spec 自定义文本格式:`#### section`、32 反引号围栏、`.` 分隔 source/html;`→` 还原为 Tab) |
| `Example.swift` | spec 示例五元组(filename/section/info/exampleNumber/source/html) |
| `RenderingTestCase.swift` | "输入 Markdown → 断言 HTML"基类协议 |
| `Asserts.swift` | `assertRendering`(失败信息自动附 source,Tab 显示为 `→`) |
| `TestResources.swift` | 定位 spec/gfmSpec/regressions 资源,兼容 SPM 与 Xcode 两种布局 |
| `TestNodes.swift` | AST 断言辅助(`find`/`tryFind`/`getChildren`) |

### 6.2 测试 target(12 个)

- `CommonMarkTests`:核心解析/渲染 + 官方 spec 全量用例 + cmark/commonmark.js 回归集 + `HTMLParserSmokeTests`。
- 10 个 `CommonMarkExt*Tests`:各扩展,普遍跑对应官方 spec 全量用例。
- `CommonMarkUITests`(17 文件、103 个方法,iOS only):核心 Markdown 渲染(黑盒经 `MarkdownView.markdown` 断言 attributedText)、HTML 路径、嵌入内容(视图安装/定位/布局纯函数断言)、组件与异步(MockURLProtocol、代际丢弃)。风格:大量桩注入(StubImageLoader、MockURLProtocol)+ `@testable` 内部测试钩子。

### 6.3 MarkdownUIDemo

iOS demo app(UIKit + Storyboard),经 CocoaPods 本地 podspec 集成:

- 13 组示例 markdown(标题/列表/任务/代码/引用/表格/图片/Alerts/删除线/链接/HTML 混排/脚注/混合长文)+ HTML snippets(27 个测试页:表格对齐/边框、Floats、GIF、视频、iFrame、阿拉伯语等,移植自 CMKCoreText Demo)。
- 含 OC 互操作示例(`ObjcExampleViewController`,验证 `<CommonMark/CommonMark-Swift.h>`)与 demo 测试(27 个 HTML 全量扫描渲染非空不崩、CocoaPods 单模块集成断言、混排测试)。

## 7. 构建与集成

| 方式 | 说明 |
|---|---|
| Swift Package Manager | `Package.swift`,13 个 library product;`CommonMarkHTMLParserC` 链接系统 `xml2`;资源经 `Bundle.module`(`entities.txt`、`default.css`) |
| CocoaPods | `commonmark-swift.podspec`;`UI` subspec = `Sources/CommonMarkUI/**` + default.css;所有 subspec 统一编译进单一 `CommonMark` 模块 |
| Xcode | `CommonMark.xcodeproj`;资源以 `Bundle(for: BundleMarker.self)` 定位 |

## 8. 设计亮点

1. **可插拔的工厂/处理器体系**:解析端(block factory / inline parser / delimiter / link / post-processor)与渲染端(node renderer factory / attribute provider)全量可插拔;"先注册者胜 + 核心兜底"的覆盖语义。
2. **防御性设计**:`maxOpenBlockParsers`、`maxInlineNesting`、`TablesExtension.maxCells` 防 DoS;`Node.deinit` 迭代拆链防栈溢出;`DefaultUrlSanitizer` URL 消毒。
3. **libxml2 隔离**:HTML 子树解析独立成 C target,规避 Linux ICU 头冲突;Swift 侧以 `AsyncStream<HTMLParserEvent>` 暴露异步事件流。
4. **扩展零耦合**:10 个扩展 target 彼此零依赖,唯一聚合点是 `CommonMarkUI`。
5. **Swift 移植偏差均有注释记录**:元类型数组替代 `Set<Class<?>>`、weak/strong 树引用、precondition 替代异常、UTF-16 索引工具对齐 Java String 语义等。
