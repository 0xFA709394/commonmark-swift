# commonmark-swift 移植设计文档

- 日期:2026-08-09
- 蓝本:commonmark-java 0.30.1-SNAPSHOT(位于 `../commonmark-java`)
- 目标:用 Swift 完整重实现 commonmark-java 框架,产出 `commonmark-swift` SPM 包

## 1. 目标与范围

**目标**:将 commonmark-java 的全部模块忠实移植到 Swift,通过 CommonMark 官方 spec 测试套件与全部移植单元测试验证行为一致性。

**范围内**:

- `commonmark` 核心模块(135 个 Java 文件):AST 节点、块解析、行内解析、HTML/Markdown/Text 三种渲染器、text 工具
- `commonmark-test-util`(Spec 测试读取/运行工具)
- 全部 11 个扩展模块:
  autolink、footnotes、gfm-alerts、gfm-strikethrough、gfm-tables、heading-anchor、image-attributes、ins、task-list-items、yaml-front-matter
- 测试:spec.txt(CommonMark 0.31.2,652 例)、gfm-spec.txt、cmark-regression.txt、commonmark.js-regression.txt + 71 个 Java 单元测试移植为 XCTest(核心 40 个 + 各扩展 31 个)

**范围外**:

- `commonmark-android-test`(Android 专用)
- `commonmark-integration-test`(Java 类路径机制测试,对 Swift 无意义)
- Maven/Gradle 构建配置、`module-info.java`、`package-info.java`(Swift 用访问级别表达封装语义)

## 2. 技术约束与总体原则

- SPM 多 target 包,Swift 5.9 语言模式,平台 macOS 13+ / iOS 16+,纯 Swift 无第三方依赖,XCTest 测试
- **结构对应 + 适度惯用**:保持与 Java 相同的模块/类/职责划分(便于对照源码与未来同步上游修复);语言层面用 Swift 惯用写法(protocol 代替接口、值类型用于纯数据、guard/可选绑定等)
- **UTF-16 偏移语义**:`SourceLine`/`Scanner` 内部存 Swift `String`,但所有位置/索引用 Int 型 UTF-16 码元偏移,`charAt` 等操作封装在 `SourceLine` 内。解析行为与 Java 完全一致,`SourceSpan` 行列号与 Java 逐点对齐
- 分层顺序移植(核心)+ 扩展阶段可并行

## 3. 包结构

```
commonmark-swift/
├── Package.swift                    (Swift 5.9, platforms: macOS 13+ / iOS 16+)
├── Sources/
│   ├── CommonMark/                  ← commonmark 核心模块
│   │   ├── Node/                    ← org.commonmark.node
│   │   ├── Parser/                  ← org.commonmark.parser (公共 API)
│   │   ├── Internal/                ← org.commonmark.internal (解析实现)
│   │   ├── Renderer/                ← org.commonmark.renderer (html/markdown/text)
│   │   ├── Text/                    ← org.commonmark.text
│   │   └── Resources/entities.txt   ← HTML5 命名实体表(SPM 资源,从 Java 仓库原样拷贝)
│   ├── CommonMarkTestUtil/          ← commonmark-test-util
│   ├── CommonMarkExtAutolink/
│   ├── CommonMarkExtFootnotes/
│   ├── CommonMarkExtGFMAlerts/
│   ├── CommonMarkExtGFMStrikethrough/
│   ├── CommonMarkExtGFMTables/
│   ├── CommonMarkExtHeadingAnchor/
│   ├── CommonMarkExtImageAttributes/
│   ├── CommonMarkExtIns/
│   ├── CommonMarkExtTaskListItems/
│   └── CommonMarkExtYAMLFrontMatter/
└── Tests/
    ├── CommonMarkTests/             ← 核心 40 个测试文件移植
    │   └── Resources/               ← spec.txt, gfm-spec.txt, cmark-regression.txt,
    │                                  commonmark.js-regression.txt(原样拷贝)
    ├── CommonMarkExtAutolinkTests/
    └── ... (每个扩展一个 test target)
```

- 每个扩展 target 仅依赖 `CommonMark`,与 Java 依赖关系一致
- 扩展 test target 依赖对应扩展 target 与 `CommonMarkTestUtil`
- 测试资源从 Java 仓库逐字节拷贝

## 4. 核心类型映射(Java → Swift)

| Java | Swift | 说明 |
|---|---|---|
| `Node` 抽象基类 | `open class Node` | 解析期树需原地突变(appendChild/unlink),引用语义必须。`firstChild`/`next` 用 `private(set) var`,`parent` 用 `weak var` |
| `Visitor` / `AbstractVisitor` | `protocol Visitor` + 协议扩展默认空实现 | 协议扩展等价于 AbstractVisitor |
| `Block` / `Paragraph` 等具体节点 | `class Paragraph: Block` 等 | 一一对应,字段映射为 `var` 属性 |
| `Parser` + `Parser.Builder` | `final class Parser` + 嵌套 `Builder` | Builder 模式保留:`Parser.builder().extensions(...).build()` |
| `HtmlRenderer.Builder` 等 | 同上 | — |
| `BlockParser`/`BlockParserFactory` 等接口 | `protocol BlockParser`/`protocol BlockParserFactory` | — |
| `BlockContinue`/`BlockStart` 静态工厂 | 小值类型 + 静态构造方法 | — |
| `SourceSpan` / `Position` | `struct SourceSpan: Equatable` | 纯数据值类型 |
| `SourceLine` / `SourceLines` | `struct SourceLine` / `struct SourceLines` | 内部存 `String`,索引为 Int 型 UTF-16 码元偏移,提供 `charAt(_:) -> Character`、`substring` 等封装 |
| `EnumSet<IncludeSourceSpans>` / `BitSet` | `OptionSet` | 如 `IncludeSourceSpans: OptionSet` |
| 需保序的 `LinkedHashMap` | `[Key: Value]` + 顺序数组,或自实现有序字典 | 如 `DefinitionMap` 保持插入序 |
| `Pattern`(regex) | 优先 `Regex`,语义不完全对齐处用 `NSRegularExpression` 兜底 | 封装在与 Java 同名的工具类型中 |
| `StringBuilder` | `String` 拼接,渲染器内用 `Writer` 封装 | — |
| `DelimiterProcessor`(泛型接口) | `protocol DelimiterProcessor` | 泛型约束用协议关联类型或类型擦除小包装表达 |
| `Extension` + `Parser.ParserExtension` 等 | `protocol Extension` + 各渲染器/解析器扩展协议 | 保持 Java 双层结构(标记协议 + 各能力扩展协议) |

访问级别:Java `public` API → Swift `public`;Java 包私有/internal 包实现 → Swift `internal`。

## 5. 解析管线

两阶段管线与 Java 完全一致:

```
输入 String
  → DocumentParser.parse()                     [阶段 1:块结构]
      按行切分(处理 \r\n/\r/\n)
      逐行:对每个开放块尝试 continue → 尝试新块 BlockStart → 添加行内容
      行结束:finalize 未匹配块
      产出:Document AST(只含块级节点,段落内容为原始文本)
  → InlineParserImpl.parse()                   [阶段 2:行内解析]
      遍历含行内内容的块(Paragraph/Heading 等)
      Scanner 逐 UTF-16 码元扫描,分发给注册的 InlineContentParser
      核心 parser:Backticks/Backslash/Entity/Html/Autolink + 分隔符(* _ [ ] ! 等)
      分隔符匹配:Bracket 栈(链接/图片) + Delimiter 链表(强调)
      链接处理:LinkProcessor(引用定义查找 DefinitionMap)
  → PostProcessor 链(扩展用)
  → Document
```

关键实现要点:

- **11 个核心块解析器**全部移植:`DocumentBlockParser`、`BlockQuoteParser`、`HeadingParser`(ATX+Setext)、`FencedCodeBlockParser`、`HtmlBlockParser`、`ThematicBreakParser`、`ListBlockParser`/`ListItemParser`、`IndentedCodeBlockParser`、`ParagraphParser`、`LinkReferenceDefinitionParser`
- **`Scanner`**(parser/beta):UTF-16 偏移语义;`peekCodePoint()`/`peekPreviousCodePoint()` 内部处理代理对拼合,对外返回完整 `Character`
- **分隔符/方括号算法**:`StaggeredDelimiterProcessor`、`Delimiter` 双向链表、`Bracket` 栈严格按 Java 逻辑移植(emphasis 处理是 CommonMark 实现中最微妙部分,逐行对应降低出错风险)
- **`LinkReferenceDefinitionParser`** 状态机逐行移植
- **`LinkScanner`**(destination/title 扫描,含括号平衡)逐行移植
- **`Html5Entities`**:`entities.txt` 作为 SPM bundle 资源,懒加载为 `[String: String]`
- **Unicode 类别判断**(`Characters.isPunctuation/isWhitespace/isLetter`):基于 `Unicode.Scalar.Properties.generalCategory` 实现,精确对应 Java `Character.getType()` 的各 case 分支(含 ASCII 特殊清单)
- **正则**:Java `Pattern` 集中在 `Parsing`(Email/URI 模式)与各 inline parser;优先 Swift `Regex` 字面量,语义不对齐处(如 `\p{L}` 组合量词)用 `NSRegularExpression` 保持原语义

配置入口与 Java 相同:`Parser.builder().extensions([...]).includeSourceSpans(...).build().parse(...)`。

**输入 API 映射说明**:Java 有 `parse(String)` 与 `parseReader(Reader)` 两个入口,后者仅是为流式 IO 提供的逐行读取便利,块解析本身始终以行为单位增量驱动。Swift 版只提供 `parse(_ input: String)`(内部按相同规则切行后走同一增量管线),不移植 Reader 抽象;这是与 Java 公共 API 的唯一有意偏差。

## 6. 渲染器

### HTML 渲染器(核心交付物,spec 测试验证对象)

- `HtmlRenderer` + `HtmlRenderer.Builder`:配置项与 Java 一一对应——`escapeHtml`、`sanitizeUrls`、`percentEncodeUrls`、`softbreak`、`attributeProviderFactories`、扩展注册
- `CoreHtmlNodeRenderer`:每种核心节点一个 `render` 方法,输出与 Java 逐字节对齐(缩进、换行、属性顺序、转义规则)
- `HtmlWriter`:`tag()`/`text()`/`raw()` 等方法对应,负责标签栈与属性输出
- `Escaping` 工具类逐行移植(HTML 转义、URL 百分号编码保留集);`DefaultUrlSanitizer` 移植协议白名单逻辑
- `AttributeProvider` 协议:允许扩展给标签加属性

### Markdown 渲染器(AST → Markdown)

- `MarkdownRenderer` + `CoreMarkdownNodeRenderer` + `MarkdownWriter`
- 行为与 Java 一致(列表标记统一 `-`/`1.`,强调统一 `*` 等)

### Text 渲染器(纯文本提取)

- `TextContentRenderer` + `CoreTextContentNodeRenderer` + `TextContentWriter`
- `LineBreakRendering` 选项对应(SOFT/SEMANTIC_LINE_BREAKS/COMPACT/STRIPPED)

### 渲染器扩展点(三种渲染器同构)

`NodeRenderer` 协议 + `NodeRendererMap` 按节点类型分发;扩展模块注册自定义 `NodeRendererFactory`。

## 7. 扩展机制与 11 个扩展

双层协议结构(与 Java 相同):

```swift
public protocol Extension {}                          // 标记协议
public protocol ParserExtension: Extension {
    func extend(parserBuilder: Parser.Builder)
}
public protocol HtmlRendererExtension: Extension {
    func extend(rendererBuilder: HtmlRenderer.Builder)
}
// Markdown/TextContent 同理
```

每个扩展对外暴露 `XxxExtension.create()` 静态工厂。扩展挂接点全部保留:自定义 `BlockParserFactory`、`InlineContentParserFactory`、`DelimiterProcessor`、`LinkProcessor`、`PostProcessor`、`NodeRendererFactory`、`AttributeProviderFactory`。

各扩展机制与规模(简单先行,footnotes 收尾):

| 扩展 | 机制 | 规模 |
|---|---|---|
| gfm-strikethrough / ins | 仅 DelimiterProcessor + 渲染器 | 小 |
| heading-anchor | 仅 AttributeProvider | 小 |
| task-list-items | PostProcessor + 渲染器 | 小 |
| image-attributes | InlineContentParser + 渲染器 | 小 |
| autolink | PostProcessor + URL/email 扫描 | 中 |
| yaml-front-matter | 自定义 BlockParser + YAML 子集 parser | 中 |
| gfm-tables | BlockParser + 行内容替换 + 渲染器 | 中 |
| gfm-alerts | BlockParser + 渲染器 | 中 |
| footnotes | 块/行内 parser + PostProcessor + 引用编号 | 大 |

## 8. 错误处理

- 解析 API 不抛错:任何输入都产生 AST(与 Java 一致),全部公共 API 非 throwing
- Java 抛 `IllegalStateException`/`IllegalArgumentException` 的非法状态点 → Swift `preconditionFailure` 或返回可选值,抛点一一对应
- 渲染器遇到未注册节点类型 → 与 Java `Renderer`/NodeRendererMap 行为一致(抛出错误,Swift 用 `preconditionFailure`)

## 9. 测试策略

1. **Spec 测试运行器**(`CommonMarkTestUtil` + `CommonMarkTests`):
   - 移植 `SpecReader`/`SpecExample`/`SpecTestCase` 等
   - 加载 `spec.txt`(652 例)、`gfm-spec.txt`(GFM 扩展示例,注册对应扩展)、`cmark-regression.txt`、`commonmark.js-regression.txt`
   - 逐例执行 `Parser → HtmlRenderer` 对比期望 HTML(精确比较,tab 显示为 → 便于定位)
2. **71 个 Java 单元测试移植为 XCTest**:核心 40 个(AST、SourceSpan、Scanner、各 parser、三种渲染器、Escaping、Usage 示例等)+ 各扩展 31 个;测试方法名保持对应
3. **验收标准**:`swift test` 全绿——spec.txt 652/652、各扩展 spec 全过、移植单元测试全过

## 10. 实施顺序

1. 核心分层移植(每层编译通过再进入下一层):
   `text 工具层 → node AST 层 → parser 公共 API → 块解析实现 → 行内解析实现 → 三种渲染器`
2. Spec 测试运行器 + spec.txt 全绿
3. 核心 40 个单元测试移植
4. 扩展按"简单 → 复杂"移植(strikethrough/ins/heading-anchor/task-list-items 先行,可并行;footnotes 收尾),每个扩展含其测试
5. 最终验收:`swift test` 全部通过
