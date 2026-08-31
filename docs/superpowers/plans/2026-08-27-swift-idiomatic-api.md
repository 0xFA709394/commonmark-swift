# Swift 习惯化 API 改造实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 将框架的 Java 式 API(builder 链、`create()` 工厂、静态工厂、静态工具类、`tryXxx` 命名)全面替换为 Swift 习惯写法,旧 API 保留为 deprecated 转发层。

**Architecture:** 每个 Java 式 API 获得一个 Swift 原生替代;旧 API 标 `@available(*, deprecated)` 并转发到新实现(行为逐位一致)。内部调用点、测试、demo 全部迁移到新 API。

**Tech Stack:** Swift 5.9,SwiftPM + Xcode 工程(CommonMark.xcodeproj),XCTest;UI 层验证用 iOS 模拟器(iPhone 17)。

**Spec:** `docs/superpowers/specs/2026-08-27-swift-idiomatic-api-design.md`

**通用验证命令:**
- macOS 全套件:`swift test`(基线:615 tests, 0 failures)
- iOS UI 套件:`xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:CommonMarkUITests`(基线:141 tests)
- 框架自身代码无 warning;例外:Task 6 的 3 个协议改名转发 trampoline 各产生 1 处预期 deprecation warning(共 3 处,Swift 无法对同模块内 deprecated 转发调用消音,属兼容层固有成本)。

**全局注意:**
- 所有 deprecated shim 用 `@available(*, deprecated, renamed: "...")`(无对应 renamed 时用 `message:`)。
- deprecated 方法体内调用新 API 不产生 warning(deprecated 上下文调用新 API 合法);反之才告警。
- 每个 Task 完成后跑 `swift build && swift test` 并 commit。
- 公共术语:migration pattern 表中的 `A → B` 表示把所有 `A` 形式的调用点机械替换为 `B`。

---

### Task 1: `Characters` 静态工具 → `CharSequenceLike` 协议扩展

**Files:**
- Modify: `Sources/CommonMark/Text/Characters.swift`(新增扩展 + 旧静态方法 deprecated 转发)
- Migrate call sites(括号内为调用次数):
  - `Sources/CommonMark/Internal/InlineParserImpl.swift` (8)
  - `Sources/CommonMarkExtGFMTables/internal/TableBlockParser.swift` (7)
  - `Sources/CommonMarkExtGFMAlerts/internal/AlertBlockParser.swift` (3)
  - `Sources/CommonMark/Internal/FencedCodeBlockParser.swift` (3)
  - `Sources/CommonMark/Internal/HeadingParser.swift` (2)
  - `Sources/CommonMark/Internal/DocumentParser.swift` (2)
  - `Sources/CommonMark/Internal/BlockQuoteParser.swift` (2)
  - `Sources/CommonMarkExtHeadingAnchor/IdGenerator.swift` (1)
  - `Sources/CommonMarkExtFootnotes/internal/FootnoteBlockParser.swift` (1)
  - `Sources/CommonMark/Renderer/Markdown/CoreMarkdownNodeRenderer.swift` (1)
  - `Sources/CommonMark/Internal/IndentedCodeBlockParser.swift`、`ListBlockParser.swift`、`ListItemParser.swift`、`ParagraphParser.swift`、`LinkReferenceDefinitionParser.swift`、`ThematicBreakParser.swift`、`YamlFrontMatterBlockParser.swift`、`AutolinkPostProcessor.swift` 等(`grep -rn "Characters\." Sources/ Tests/` 全量)

**新 API(写在 Characters.swift 尾部):**

```swift
/// 序列级字符判定/查找(等价 Java `Characters` 静态方法的 Swift 习惯形态)。
/// 索引均为 UTF-16 码元偏移;查找类方法未命中返回 -1(与 Java 一致)。
extension CharSequenceLike {
    public func isSpaceOrTab(at index: Int) -> Bool { ... }  // 现 Characters.isSpaceOrTab 的实现体原样搬入
    public func isLetter(at index: Int) -> Bool { Characters.isLetterCodePoint(charAt(index)) }
    public var isBlank: Bool { skipSpaceTab(from: 0, to: utf16Count) == utf16Count }
    public var hasNonSpace: Bool { skip(" ", from: 0, to: utf16Count) != utf16Count }
    public func firstIndex(of c: Character, from startIndex: Int) -> Int { ... }      // 现 find
    public func firstLineBreakIndex(from startIndex: Int) -> Int { ... }              // 现 findLineBreak
    public func skip(_ c: Character, from startIndex: Int, to endIndex: Int) -> Int { ... }
    public func skipBackwards(_ c: Character, from startIndex: Int, to lastIndex: Int) -> Int { ... }
    public func skipSpaceTab(from startIndex: Int, to endIndex: Int) -> Int { ... }
    public func skipSpaceTabBackwards(from startIndex: Int, to lastIndex: Int) -> Int { ... }
}
```

**Characters 静态方法处理:**
- 序列方法(上面已迁移的)改为 deprecated 转发,例:
  ```swift
  @available(*, deprecated, renamed: "CharSequenceLike.isSpaceOrTab(at:)")
  public static func isSpaceOrTab<S: CharSequenceLike>(_ s: S, _ index: Int) -> Bool {
      s.isSpaceOrTab(at: index)
  }
  ```
- 单字符判定 `isLetterCodePoint`/`isPunctuationCodePoint`/`isWhitespaceCodePoint` **保留不 deprecated**(作用于 Character,不属序列工具)。

**Migration pattern(调用点):**

| 旧 | 新 |
|---|---|
| `Characters.isBlank(s)` | `s.isBlank` |
| `Characters.hasNonSpace(s)` | `s.hasNonSpace` |
| `Characters.isSpaceOrTab(s, i)` | `s.isSpaceOrTab(at: i)` |
| `Characters.isLetter(s, i)` | `s.isLetter(at: i)` |
| `Characters.find(c, s, i)` | `s.firstIndex(of: c, from: i)` |
| `Characters.findLineBreak(s, i)` | `s.firstLineBreakIndex(from: i)` |
| `Characters.skip(c, s, a, b)` | `s.skip(c, from: a, to: b)` |
| `Characters.skipBackwards(c, s, a, b)` | `s.skipBackwards(c, from: a, to: b)` |
| `Characters.skipSpaceTab(s, a, b)` | `s.skipSpaceTab(from: a, to: b)` |
| `Characters.skipSpaceTabBackwards(s, a, b)` | `s.skipSpaceTabBackwards(from: a, to: b)` |

注意 `isBlank`/`hasNonSpace` 由函数变属性后调用点去掉括号。

- [x] **Step 1:** 在 Characters.swift 加扩展并迁移实现体;旧静态方法改为 deprecated 转发
- [x] **Step 2:** `swift build` 通过,框架调用点仍有 deprecation warnings
- [x] **Step 3:** 按 migration pattern 迁移 Sources/ 与 Tests/ 全部调用点;`swift build 2>&1 | grep -c "deprecated"` 应只剩 Task 6 预留的 0 处(本任务无协议改名)
- [x] **Step 4:** `swift test` 全绿
- [x] **Step 5:** Commit: `refactor(core): Characters 静态工具迁移为 CharSequenceLike 扩展`

---

### Task 2: `OrderedMap` 下标化

**Files:**
- Modify: `Sources/CommonMark/Renderer/Html/OrderedMap.swift`
- Migrate call sites: `grep -rn "\.put(\|\.get(\|getKeySet" Sources/ Tests/ --include="*.swift"` 全量(主要在 `HtmlWriter`、`CoreHtmlNodeRenderer`、各扩展 renderer、`ImageAttributesDelimiterProcessor`)

**新 API:**

```swift
extension OrderedMap {
    /// 下标访问(等价 put/get);赋 nil 表示移除该键
    public subscript(key: String) -> String? {
        get { get(key) }
        set {
            if let value = newValue {
                put(key, value)
            } else {
                _ = remove(key)
            }
        }
    }

    /// 按插入序的键集合(取代 getKeySet)
    public var keys: [String] { ... }
}
```

旧 `put(_:_:)`/`get(_:)`/`getKeySet()` 标 deprecated(`renamed:` 分别指向 subscript / `keys`)。`remove`/`isEmpty`/`copy` 不动。

**Migration pattern:** `map.put(k, v)` → `map[k] = v`;`map.get(k)` → `map[k]`;`map.getKeySet()` → `map.keys`。

- [x] **Step 1:** 实现下标与 keys(注意 `remove` 现有签名,若无返回值则下标 setter 里直接调用)
- [x] **Step 2:** 迁移全部调用点,`swift build` 无 deprecation warning
- [x] **Step 3:** `swift test` 全绿
- [x] **Step 4:** Commit: `refactor(core): OrderedMap 支持下标访问`

---

### Task 3: `SourceSpan`/`SourceLine`/`SourceLines` 静态工厂 → init

**Files:**
- Modify: `Sources/CommonMark/Node/SourceSpan.swift`、`Sources/CommonMark/Parser/SourceLine.swift`、`Sources/CommonMark/Parser/SourceLines.swift`
- Migrate call sites:`grep -rn "SourceSpan\.of\|SourceLine\.of\|SourceLines\.of\|SourceLines\.empty" Sources/ Tests/` 全量

**新 API:**

```swift
// SourceSpan
public init(lineIndex: Int, columnIndex: Int, inputIndex: Int, length: Int) { ... }
// SourceLine
public init(content: String, span: SourceSpan?) { ... }
// SourceLines(消除 of/empty 的静态工厂)
public init() {}
public init(_ sourceLine: SourceLine) { ... }
public init(_ sourceLines: [SourceLine]) { ... }
```

旧 API 保留为 deprecated 转发:`SourceSpan.of(...)`、`SourceLine.of(_:_:)`、`SourceLines.empty()`、`SourceLines.of(_:)`(两个重载)。

**Migration pattern:**

| 旧 | 新 |
|---|---|
| `SourceSpan.of(l, c, i, n)` | `SourceSpan(lineIndex: l, columnIndex: c, inputIndex: i, length: n)` |
| `SourceLine.of(c, s)` | `SourceLine(content: c, span: s)` |
| `SourceLines.empty()` | `SourceLines()` |
| `SourceLines.of(l)` / `SourceLines.of(ls)` | `SourceLines(l)` / `SourceLines(ls)` |

- [x] **Step 1:** 加 init + deprecated 静态转发
- [x] **Step 2:** 迁移全部调用点,build 无 warning
- [x] **Step 3:** `swift test` 全绿
- [x] **Step 4:** Commit: `refactor(core): SourceSpan/SourceLine/SourceLines 改用初始化器`

---

### Task 4: `BlockContinue` → 真 enum

**Files:**
- Modify: `Sources/CommonMark/Parser/Block/BlockContinue.swift`
- Modify: `Sources/CommonMark/Internal/DocumentParser.swift`(读取点:约 170-178 行)
- Migrate producers: `grep -rln "BlockContinue\." Sources/ --include="*.swift"`(各 block parser)

**新实现(已验证 Swift 允许 enum case 与同名 deprecated 静态方法共存于扩展):**

```swift
/// 块解析继续的结果;nil 表示不匹配(原 `BlockContinue.none()`)。
public enum BlockContinue {
    /// 在指定 UTF-16 索引处继续
    case atIndex(Int)
    /// 在指定列处继续(处理 tab 展开)
    case atColumn(Int)
    /// 块已完整,不再消费后续行
    case finished
}

@available(*, deprecated, message: "直接返回 enum case 或 nil")
extension BlockContinue {
    public static func none() -> BlockContinue? { nil }
    public static func atIndex(_ newIndex: Int) -> BlockContinue? { .atIndex(newIndex) }
    public static func atColumn(_ newColumn: Int) -> BlockContinue? { .atColumn(newColumn) }
    public static func finished() -> BlockContinue? { .finished }
}
```

**DocumentParser 读取点改为 switch:**

```swift
// 原:if blockContinue.finalize {...} else if blockContinue.newIndex != -1 {...} else if newColumn...
switch blockContinue {
case .finished:
    // finalize 分支原逻辑
case .atIndex(let index):
    setNewIndex(index)
case .atColumn(let column):
    setNewColumn(column)
case nil:
    // 不匹配分支原逻辑
}
```

**Migration pattern:** `return BlockContinue.atIndex(i)` → `return .atIndex(i)`;`return BlockContinue.none()` → `return nil`;`BlockContinue.finished()` → `.finished`。生产端返回类型已是 `BlockContinue?`,enum case 直接可用。

- [x] **Step 1:** 改写 BlockContinue.swift(struct → enum + deprecated 扩展)
- [x] **Step 2:** 迁移 DocumentParser switch 与全部生产端;`swift build` 无 warning
- [x] **Step 3:** `swift test` 全绿
- [x] **Step 4:** Commit: `refactor(core): BlockContinue 改为 enum`

---

### Task 5: `BlockStart` → struct 值语义

**Files:**
- Modify: `Sources/CommonMark/Parser/Block/BlockStart.swift`
- Migrate producers: `grep -rln "BlockStart\." Sources/ --include="*.swift"`(各 block parser 的 `tryStart`)

**新实现:**

```swift
/// 块解析开始的结果;nil 表示不匹配(原 `BlockStart.none()`)。
/// 值类型:链式修饰返回修改后的副本。
public struct BlockStart {

    public var blockParsers: [any BlockParser]
    public var newIndex = -1
    public var newColumn = -1
    public var replaceActiveBlockParser = false
    public var replaceParagraphLines = 0

    public init(_ blockParsers: any BlockParser...) {
        self.blockParsers = blockParsers
    }

    public init(_ blockParsers: [any BlockParser]) {
        self.blockParsers = blockParsers
    }

    public func atIndex(_ newIndex: Int) -> BlockStart {
        var copy = self; copy.newIndex = newIndex; return copy
    }

    public func atColumn(_ newColumn: Int) -> BlockStart {
        var copy = self; copy.newColumn = newColumn; return copy
    }

    public func replaceParagraphLines(_ lines: Int) -> BlockStart {
        precondition(lines >= 1, "Lines must be >= 1")
        var copy = self; copy.replaceParagraphLines = lines; return copy
    }

    public func replacingActiveBlockParser() -> BlockStart {
        var copy = self; copy.replaceActiveBlockParser = true; return copy
    }
}

@available(*, deprecated, message: "用 BlockStart(...) 初始化器;不匹配时返回 nil")
extension BlockStart {
    public static func none() -> BlockStart? { nil }
    public static func of(_ blockParsers: any BlockParser...) -> BlockStart { BlockStart(blockParsers) }
}
```

注意:`BlockStart` 中现有 `@available(*, deprecated) replacingActiveBlockParser()`(历史遗留)与新链式版本合并——统一为 struct 的副本式方法,把旧的 deprecated 标记去掉(它本就是替代 API 的名字;现恢复为正式 API)。

**Migration pattern:** `BlockStart.of(p)` → `BlockStart(p)`;`BlockStart.none()` → `nil`;`.atIndex(i)`/`.atColumn(c)`/`.replaceParagraphLines(n)` 链式调用形式不变(只是从 class 变 struct 副本)。

- [x] **Step 1:** 改写 BlockStart.swift
- [x] **Step 2:** 迁移全部生产端;build 无 warning
- [x] **Step 3:** `swift test` 全绿(关注 HeadingParser/Alerts 的 replaceParagraphLines/replacingActiveBlockParser 路径)
- [x] **Step 4:** Commit: `refactor(core): BlockStart 改为值类型`

---

### Task 6: 协议/基类方法改名(`tryContinue`/`tryStart`/`tryParse`)

**Files:**
- Modify: `Sources/CommonMark/Parser/Block/BlockParser.swift`、`AbstractBlockParser.swift`、`BlockParserFactory.swift`、`AbstractBlockParserFactory.swift`、`Parser/Beta/InlineContentParser.swift`
- Migrate 实现者:`grep -rln "tryContinue\|tryStart\|tryParse" Sources/`(29 个文件,含扩展)
- Migrate 引擎调用点:`DocumentParser.swift`(tryContinue/tryStart)、`InlineParserImpl.swift`(tryParse)

**改名映射:**

| 旧 | 新 |
|---|---|
| `BlockParser.tryContinue(_:)` | `BlockParser.continueParsing(_:)` |
| `BlockParserFactory.tryStart(_:_:)` | `BlockParserFactory.start(_:matched:)` |
| `InlineContentParser.tryParse(_:)` | `InlineContentParser.parse(_:)` |

**兼容结构(以 BlockParser 为例;协议加新需求 + 基类转发):**

```swift
public protocol BlockParser {
    @available(*, deprecated, renamed: "continueParsing(_:)")
    func tryContinue(_ parserState: ParserState) -> BlockContinue?
    func continueParsing(_ parserState: ParserState) -> BlockContinue?
    // ...其余需求不变
}

open class AbstractBlockParser: BlockParser {
    // 旧 override 点;默认实现保持"必须覆盖"语义
    @available(*, deprecated, renamed: "continueParsing(_:)")
    open func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        preconditionFailure("tryContinue must be overridden by subclass")
    }

    // 新 override 点;默认转发到旧方法以兼容未迁移的子类。
    // 此调用是兼容层 trampoline,会产生 1 处预期 deprecation warning(见计划头说明)。
    open func continueParsing(_ parserState: ParserState) -> BlockContinue? {
        tryContinue(parserState)
    }
}
```

`AbstractBlockParserFactory` / `InlineContentParser`(无基类的协议)同模式:
- 无基类的协议(`BlockParserFactory`、`InlineContentParser`):新需求给默认实现转发旧需求(默认实现体是唯一的 warning 点);旧需求保持必需(不破坏"至少实现一个"的约束——旧实现者仍满足协议)。
- 引擎(`DocumentParser`/`InlineParserImpl`)改为只调新名字。

**Migration pattern:** 所有 `override func tryContinue(` → `override func continueParsing(`;`func tryStart(` → `func start(_ state: ParserState, matched matchedBlockParser: MatchedBlockParser)`;`func tryParse(` → `func parse(`。调用点 `parser.tryContinue(state)` → `parser.continueParsing(state)`;`factory.tryStart(state, matched)` → `factory.start(state, matched: matched)`;`p.tryParse(state)` → `p.parse(state)`。

- [x] **Step 1:** 三个协议 + 基类按上述结构改写
- [x] **Step 2:** 迁移 29 个实现者文件与引擎调用点
- [x] **Step 3:** `swift build` 仅剩 3 处预期 trampoline warning;`swift test` 全绿
- [x] **Step 4:** Commit: `refactor(core): 协议方法改名 continueParsing/start/parse`

---

### Task 7: `Parser.Configuration` + 新初始化器

**Files:**
- Modify: `Sources/CommonMark/Parser/Parser.swift`

**关键实现约束:** `Builder.extensions(_:)` 有副作用(调用 `ext.extend(parserBuilder:)` 向各 custom 列表追加),因此 **Builder 保留为内部构造引擎**;`Configuration` 通过驱动 Builder 落地,保证行为逐位一致。

**新代码(Parser.swift 内):**

```swift
extension Parser {
    /// 解析器配置(值类型)。组装后传入 `Parser(configuration:)`。
    ///
    /// 注意:`extensions` 最先应用(其 extend 副作用进入各 custom 列表),
    /// 然后才追加 `customXxx` 数组——即扩展注册的组件排在显式注册之前。
    public struct Configuration {
        public var extensions: [any Extension] = []
        public var enabledBlockTypes: [Block.Type] = DocumentParser.defaultBlockParserTypes
        public var includeSourceSpans: IncludeSourceSpans = .none
        public var maxOpenBlockParsers = 100
        public var maxInlineNesting = 100
        public var customBlockParserFactories: [any BlockParserFactory] = []
        public var customInlineContentParserFactories: [any InlineContentParserFactory] = []
        public var customDelimiterProcessors: [any DelimiterProcessor] = []
        public var linkProcessors: [any LinkProcessor] = []
        public var linkMarkers: Set<Character> = []
        public var postProcessors: [any PostProcessor] = []
        public var inlineParserFactory: (any InlineParserFactory)?

        public init() {}
    }

    public convenience init() {
        self.init(configuration: Configuration())
    }

    public convenience init(_ configure: (inout Configuration) -> Void) {
        var configuration = Configuration()
        configure(&configuration)
        self.init(configuration: configuration)
    }

    public convenience init(configuration: Configuration) {
        let builder = Builder()
        builder.enabledBlockTypes = configuration.enabledBlockTypes
        builder.includeSourceSpans = configuration.includeSourceSpans
        builder.maxOpenBlockParsers = configuration.maxOpenBlockParsers
        builder.maxInlineNesting = configuration.maxInlineNesting
        builder.inlineParserFactory = configuration.inlineParserFactory
        // 扩展先应用(副作用注册 custom 组件)
        _ = builder.extensions(configuration.extensions)
        // 显式注册排在扩展之后
        configuration.customBlockParserFactories.forEach { builder.blockParserFactories.append($0) }
        configuration.customInlineContentParserFactories.forEach { builder.inlineContentParserFactories.append($0) }
        configuration.customDelimiterProcessors.forEach { builder.delimiterProcessors.append($0) }
        configuration.linkProcessors.forEach { builder.linkProcessors.append($0) }
        configuration.linkMarkers.forEach { builder.linkMarkers.insert($0) }
        configuration.postProcessors.forEach { builder.postProcessors.append($0) }
        self.init(builder)
    }
}
```

注意 `enabledBlockTypes` 的校验与规范化(现 `Builder.enabledBlockTypes(_:)` 方法内的 `checkEnabledBlockTypes` + 规范序过滤)需要覆盖 Configuration 路径:`init(configuration:)` 里改为调用 `builder.enabledBlockTypes(configuration.enabledBlockTypes)` 以复用该校验。

`builder()` 与 `Builder` 类整体标 `@available(*, deprecated, message: "use Parser(configuration:)")`;`Builder` 各方法与 `build()` 不动(协议 `ParserExtension.extend(parserBuilder:)` 仍引用 Builder,保持编译)。`Builder` 内部使用处(`extend(parserBuilder:)`)是 deprecated 类型上的调用——扩展的 `extend` 实现在框架内,会产生 warning;对策:`ParserExtension` 协议签名不变,但框架内各扩展的 `extend(parserBuilder:)` 实现会调用 deprecated 的 Builder 方法(如 `customBlockParserFactory`)→ 产生 warning。

**对策(关键):** 给 `Parser.Builder` 加 internal 非 deprecated 的追加方法(如 `func _appendBlockParserFactory(_:)` 等),框架内扩展的 `extend` 实现改用 internal 方法;public deprecated 方法转发到 internal 方法。这样框架内零 warning,外部旧代码用 public 方法收到 deprecation 引导。

渲染器扩展协议(`HtmlRendererExtension` 等)同理处理。

- [x] **Step 1:** 实现 Configuration + 3 个 init;Builder 标 deprecated;Builder 各 public 方法拆出 internal 实现供框架内扩展使用
- [x] **Step 2:** 迁移框架内所有 `Parser.builder()` 调用点(扩展的 extend 实现改用 internal 追加方法)
- [x] **Step 3:** build 无新增 warning;`swift test` 全绿
- [x] **Step 4:** Commit: `feat(core): Parser.Configuration 与新初始化器,Builder 转 deprecated`

---

### Task 8: `HtmlRenderer.Configuration` + 新初始化器

**Files:**
- Modify: `Sources/CommonMark/Renderer/Html/HtmlRenderer.swift`

**新代码:**

```swift
extension HtmlRenderer {
    public struct Configuration {
        public var softbreak = "\n"
        public var escapeHtml = false
        public var sanitizeUrls = false
        public var urlSanitizer: any UrlSanitizer = DefaultUrlSanitizer()
        public var percentEncodeUrls = false
        public var omitSingleParagraphP = false
        public var attributeProviderFactories: [any AttributeProviderFactory] = []
        public var nodeRendererFactories: [any HtmlNodeRendererFactory] = []
        public var extensions: [any Extension] = []

        public init() {}
    }

    public convenience init() { self.init(configuration: Configuration()) }
    public convenience init(_ configure: (inout Configuration) -> Void) {
        var configuration = Configuration()
        configure(&configuration)
        self.init(configuration: configuration)
    }
    public convenience init(configuration: Configuration) {
        let builder = Builder()
        builder.softbreak = configuration.softbreak
        builder.escapeHtml = configuration.escapeHtml
        builder.sanitizeUrls = configuration.sanitizeUrls
        builder.urlSanitizer = configuration.urlSanitizer
        builder.percentEncodeUrls = configuration.percentEncodeUrls
        builder.omitSingleParagraphP = configuration.omitSingleParagraphP
        _ = builder.extensions(configuration.extensions)
        configuration.attributeProviderFactories.forEach { builder.attributeProviderFactories.append($0) }
        configuration.nodeRendererFactories.forEach { builder.nodeRendererFactories.append($0) }
        self.init(builder)
    }
}
```

`builder()`/`Builder` 标 deprecated;`HtmlRendererExtension.extend(rendererBuilder:)` 的框架内实现改用 Builder 的 internal 追加方法(同 Task 7 对策)。

- [x] **Step 1-4:** 同 Task 7 节奏;`swift test` 全绿
- [x] **Step 5:** Commit: `feat(core): HtmlRenderer.Configuration 与新初始化器`

---

### Task 9: `MarkdownRenderer`/`TextContentRenderer` Configuration

**Files:**
- Modify: `Sources/CommonMark/Renderer/Markdown/MarkdownRenderer.swift`、`Sources/CommonMark/Renderer/Text/TextContentRenderer.swift`

**Configuration 字段:**
- MarkdownRenderer:`lineSeparator = "\n"`、`nodeRendererFactories: [any MarkdownNodeRendererFactory] = []`、`extensions: [any Extension] = []`
- TextContentRenderer:`lineBreakRendering = .compact`、`nodeRendererFactories: [any TextContentNodeRendererFactory] = []`、`extensions: [any Extension] = []`

模式与 Task 8 相同(deprecated Builder 保留为内部引擎;`MarkdownRendererExtension`/`TextContentRendererExtension` 框架内实现改 internal 追加方法)。

注意 `TextContentRenderer.Builder.stripNewlines(_:)` 已是 deprecated,原样保留。

- [x] **Step 1-4:** 同 Task 8;`swift test` 全绿
- [x] **Step 5:** Commit: `feat(core): Markdown/TextContent Renderer Configuration`

---

### Task 10: 扩展入口 `create()`/builder → init

**Files(每个扩展一处;旧 API 标 deprecated 转发):**

| 文件 | 新 init |
|---|---|
| `CommonMarkExtGFMStrikethrough/StrikethroughExtension.swift` | `public init(requiresTwoTildes: Bool = false)` |
| `CommonMarkExtIns/InsExtension.swift` | `public init()` |
| `CommonMarkExtImageAttributes/ImageAttributesExtension.swift` | `public init()` |
| `CommonMarkExtTaskListItems/TaskListItemsExtension.swift` | `public init()` |
| `CommonMarkExtAutolink/AutolinkExtension.swift` | `public init(linkTypes: Set<AutolinkType> = Set(AutolinkType.allCases))` |
| `CommonMarkExtFootnotes/FootnotesExtension.swift` | `public init(inlineFootnotes: Bool = false)` |
| `CommonMarkExtGFMTables/TablesExtension.swift` | `public init(maxCells: Int? = TablesExtension.defaultMaxCells)` |
| `CommonMarkExtHeadingAnchor/HeadingAnchorExtension.swift` | `public init(defaultId: String = "id", idPrefix: String = "", idSuffix: String = "")` |
| `CommonMarkExtGFMAlerts/AlertsExtension.swift` | `public init(allowedTypes: [String: String]? = nil, allowsCustomTitles: Bool = false, allowsNestedAlerts: Bool = false)`(nil → `standardTypes`) |
| `CommonMarkExtYAMLFrontMatter/YamlFrontMatterExtension.swift` | `public init()` 与 `public init(parserFactory: any FrontMatterParserFactory)` |

**要点:**
- 各扩展的存储属性已有,把 `private init(_ builder:)` 改为上述 public init(直接赋值);`create()`/`builder()`/`Builder` 保留为 deprecated 转发(`create()` 返回类型从 `any Extension` 收紧为具体类型会更佳——但返回类型变更属签名变化:deprecated shim 保留原签名 `-> any Extension` 转发 `self.init(...)`;新 init 自然是具体类型)。
- 扩展的 `extend(parserBuilder:)` 等实现若在本任务前已改用 Task 7/8/9 的 internal 方法,本任务不需再动。
- 迁移 Sources/Tests/ 内所有 `XxxExtension.create()` 与 builder 链调用点。

- [x] **Step 1:** 10 个扩展改造
- [x] **Step 2:** 迁移调用点;build 无新增 warning
- [x] **Step 3:** `swift test` 全绿
- [x] **Step 4:** Commit: `feat(ext): 扩展入口改为初始化器,create()/builder 转 deprecated`

---

### Task 11: 测试迁移 + DeprecationShimsTests

**Files:**
- Migrate: `Tests/` 下所有使用旧 API 的测试(`grep -rln "builder()\|\.create()\|SourceSpan.of\|BlockContinue\.\|BlockStart\.\|Characters\.\|\.put(\|tryContinue\|tryStart\|tryParse" Tests/`)
- Create: `Tests/CommonMarkTests/test/DeprecationShimsTests.swift`

**DeprecationShimsTests 内容(锁定旧 API 转发行为;文件内集中允许 deprecation warning——用注释说明,测试目标正是旧 API):**

```swift
import XCTest
@testable import CommonMark

/// 锁定 deprecated 旧 API 的转发行为:与新 API 输出一致即视为兼容。
/// 本文件刻意调用 deprecated API,warning 属预期。
final class DeprecationShimsTests: XCTestCase {

    func testParserBuilderEquivalentToConfiguration() {
        let markdown = "# Hi\n\n- a\n- b\n"
        let oldResult = Parser.builder().includeSourceSpans(.blocksAndInlines).build().parse(markdown)
        let newResult = Parser(configuration: .init(includeSourceSpans: .blocksAndInlines)).parse(markdown)
        XCTAssertEqual(HtmlRenderer().render(oldResult), HtmlRenderer().render(newResult))
        XCTAssertEqual(oldResult.sourceSpans.count, newResult.sourceSpans.count)
    }

    func testHtmlRendererBuilderEquivalentToConfiguration() {
        let doc = Parser().parse("a <b>c</b> & d")
        let oldHtml = HtmlRenderer.builder().escapeHtml(true).build().render(doc)
        let newHtml = HtmlRenderer(configuration: .init(escapeHtml: true)).render(doc)
        XCTAssertEqual(oldHtml, newHtml)
    }

    func testBlockContinueStatics() {
        if case .atIndex(3)? = BlockContinue.atIndex(3) {} else { XCTFail("atIndex 转发失败") }
        if case .atColumn(4)? = BlockContinue.atColumn(4) {} else { XCTFail("atColumn 转发失败") }
        if case .finished? = BlockContinue.finished() {} else { XCTFail("finished 转发失败") }
        XCTAssertNil(BlockContinue.none())
    }

    func testBlockStartStatics() {
        final class StubBlock: CustomBlock {}
        final class StubBlockParser: AbstractBlockParser {
            private let stubBlock = StubBlock()
            override var block: Block { stubBlock }
        }
        let start = BlockStart.of(StubBlockParser()).atIndex(3)
        XCTAssertEqual(start.newIndex, 3)
        XCTAssertEqual(start.blockParsers.count, 1)
        XCTAssertNil(BlockStart.none())
    }

    func testSourceSpanOf() {
        XCTAssertEqual(SourceSpan.of(1, 2, 3, 4), SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 4))
    }

    func testOrderedMapPutGet() {
        let map = OrderedMap()
        map.put("a", "1")
        XCTAssertEqual(map.get("a"), "1")
        XCTAssertEqual(map["a"], "1")
        map["b"] = "2"
        XCTAssertEqual(map.get("b"), "2")
        XCTAssertEqual(Array(map.getKeySet()), map.keys)
    }

    func testCharactersStatics() {
        XCTAssertTrue(Characters.isBlank("  \t "))
        XCTAssertEqual(Characters.find("x", "aax", 0), "aax".firstIndex(of: "x", from: 0))
        XCTAssertTrue(Characters.isSpaceOrTab("a b", 1))
    }
}
```

(Deprecated 调用在测试里会产生 build warning——属预期,不消音;在计划头部说明。)

- [x] **Step 1:** 迁移全部测试到新 API(注意:spec 测试驱动文件不动语义只换调用形式)
- [x] **Step 2:** 新增 DeprecationShimsTests;`swift test` 全绿
- [x] **Step 3:** Commit: `test: 测试迁移到新 API,新增 deprecation shim 锁定测试`

---

### Task 12: Demo/文档迁移 + 最终验证

**Files:**
- Migrate: `MarkdownUIDemo/` 与 `CocoaPodsTests/` 内旧 API 调用点(`grep -rn "builder()\|\.create()" MarkdownUIDemo/ CocoaPodsTests/ --include="*.swift"`)
- Modify: `Architecture.md`(示例代码改新 API)、各扩展文件头注释中的示例
- Modify: `docs/superpowers/specs/2026-08-27-swift-idiomatic-api-design.md` 状态行(若有偏差回填)

- [x] **Step 1:** Demo/CocoaPodsTests 迁移;`swift build` 全包无 warning(Task 6 的 3 处 trampoline + DeprecationShimsTests 的预期 warning 除外)
- [x] **Step 2:** `swift test` 全绿
- [x] **Step 3:** iOS 模拟器 `xcodebuild test ... -only-testing:CommonMarkUITests` 全绿(UI 层引用了 core API,需验证)
- [x] **Step 4:** Architecture.md 示例更新
- [x] **Step 5:** Commit: `docs+chore: demo/文档迁移到新 API`

---

## Self-Review 记录

- Spec 覆盖:①Builder→Configuration(Task 7/8/9)②create()→init(Task 10)③静态工厂→init/nil(Task 3/4/5)④静态工具/命名(Task 1/2/6)——全覆盖;deprecated 兼容层每个 Task 内完成,行为由 Task 11 锁定。
- 已核对的语言可行性:enum case 与同名 deprecated static 共存(实测通过);deprecated 转发在 deprecated 上下文无 warning;协议改名用「新需求 + 基类转发」结构,旧实现者不受损。
- 预期 warning 白名单:Task 6 的 3 处 trampoline + DeprecationShimsTests(刻意调用旧 API)。
- 类型一致性:`start(_:matched:)`、`continueParsing(_:)`、`parse(_:)` 命名在 Task 6 统一,后续 Task 不再引用旧名。
