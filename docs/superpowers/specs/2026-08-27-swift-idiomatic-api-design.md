# Swift 习惯化 API 改造设计

**日期:** 2026-08-27
**状态:** 已确认(用户逐节批准)

## 目标

框架移植自 commonmark-java,大量 API 是 Java 式写法(builder 链、`create()` 工厂、静态工厂方法 `Xxx.of()`、静态工具类 `Characters.xxx(s, i)`、`tryStart`/`tryContinue` 命名等)。本次将框架全面改为 Swift 习惯写法,同时**保留旧 API 作为 `@available(*, deprecated, renamed:)` 转发层**,给接入方迁移窗口(当前版本 0.1.0,未发布 1.0)。

不改的部分:Visitor 双分派(架构核心)、Node 树 API(`appendChild` 等 DOM 式命名已足够习惯化)、CommonMarkUI 的 `@objc` 命名(ObjC 兼容要求)。

## 已确认的关键决策

| 决策点 | 结论 |
|---|---|
| 范围 | 全面 Swift 化:公开门面 + 扩展作者 API + 内部实现的命名与结构 |
| 兼容性 | 旧 API 保留为 deprecated 转发,不硬删 |
| 门面风格 | `Configuration` 值类型 + `init(configuration:)` + 闭包便捷构造 `Parser { $0.extensions = [...] }` |
| 覆盖模式 | ①Builder→Configuration/init ②create()/工厂→init ③静态工厂→init/nil ④静态工具→协议扩展 + 命名习惯 |

## 详细设计

### 1. 门面 API(Builder → Configuration)

```swift
// 之前
let parser = Parser.builder().extensions([ext]).includeSourceSpans(.blocksAndInlines).build()
let renderer = HtmlRenderer.builder().escapeHtml(true).sanitizeUrls(true).build()

// 之后
let parser = Parser(configuration: Parser.Configuration(extensions: [ext], includeSourceSpans: .blocksAndInlines))
let parser2 = Parser { $0.extensions = [ext] }   // 闭包便捷构造
let parser3 = Parser()                            // 默认
let renderer = HtmlRenderer(configuration: .init(escapeHtml: true, sanitizeUrls: true))
```

- `Parser.Configuration`:struct,现有 Builder 的 12 个选项(extensions、enabledBlockTypes、includeSourceSpans、maxOpenBlockParsers、maxInlineNesting、customBlockParserFactories、customInlineContentParserFactories、customDelimiterProcessors、linkProcessors、linkMarkers、postProcessors、inlineParserFactory)全部变为有默认值的 public var,直接用 memberwise init。数组型选项为 `var [T]`,语义与 Builder 追加等价(Configuration 组装时顺序即追加顺序)。
- `HtmlRenderer.Configuration`(9 项)、`MarkdownRenderer.Configuration`、`TextContentRenderer.Configuration` 同理。
- 便捷 init:`init()`(默认配置)、`init(_ configure: (inout Configuration) -> Void)`。
- 旧 `builder()` 与 Builder 各配置方法标 deprecated 并逐字段转发,行为与现状逐位一致。**实施偏差:Builder 类本身不标 deprecated**——`ParserExtension.extend(parserBuilder:)` 等协议签名引用该类型,标在类上会让所有扩展模块的 `extend` 实现产生无法在用例处消除的警告(详见 Parser.swift 注释)。

### 2. 扩展入口(create()/工厂 → init)

`create()` 返回 `any Extension` 存在化类型是 Java 习惯;Swift 直接公开 init、返回具体类型:

| 扩展 | 新 API |
|---|---|
| Strikethrough | `StrikethroughExtension(requiresTwoTildes: Bool = false)` |
| Ins / ImageAttributes / TaskListItems | `XxxExtension()`(公开 init) |
| Autolink | `AutolinkExtension(linkTypes: Set<AutolinkType> = .init(AutolinkType.allCases))` |
| Footnotes | `FootnotesExtension(inlineFootnotes: Bool = false)` |
| Tables | `TablesExtension(maxCells: Int? = TablesExtension.defaultMaxCells)`(显式传 `nil` = 无上限,与现状一致) |
| HeadingAnchor | `HeadingAnchorExtension(defaultId: String = "id", idPrefix: String = "", idSuffix: String = "")` |
| Alerts | `AlertsExtension(allowedTypes: [String:String]? = nil, allowsCustomTitles: Bool = false, allowsNestedAlerts: Bool = false)`(`allowedTypes` 为 nil 时用 `standardTypes`;`addCustomType` 场景由该字典表达) |
| YAMLFrontMatter | `YamlFrontMatterExtension()` / `YamlFrontMatterExtension(parserFactory: any FrontMatterParserFactory)` |

旧 `create()`/`builder()` 全部保留为 deprecated 转发。

### 3. 解析器内部 / 扩展作者 API

- **`BlockContinue` → 真 enum**:`case atIndex(Int)`、`case atColumn(Int)`、`case finished`;`nil` 表示 none。消除 `-1` 哨兵,`DocumentParser` 内部改 switch 匹配。旧 `none()`/`atIndex(_:)`/`atColumn(_:)`/`finished()` 静态方法保留为 deprecated 转发。**实施细节:**`atIndex(_:)`/`atColumn(_:)` 与 enum case 同名同签名,转发方法须标 `@_disfavoredOverload`,否则重载解析恒选中静态方法导致无限递归/无法消音的 warning;标记后旧写法静默落到 case 上,语义不变。
- **`BlockStart` → struct(值语义)**:`BlockStart(parsers:)` 取代 `BlockStart.of(...)`;`atIndex`/`atColumn`/`replaceParagraphLines` 返回修改后的副本(链式);`none()` → `nil`。`replaceActiveBlockParser` 保持为 public var。
- **`SourceLine.of` → `SourceLine(content:span:)`;`SourceSpan.of(line, col, input, len)` → `SourceSpan(lineIndex:columnIndex:inputIndex:length:)`(标签顺序与原 `of` 实参一一对应,保证迁移是机械替换);`SourceLines.of` → init**。旧静态方法 deprecated 转发。
- **`Characters` → `CharSequenceLike` 协议扩展**:`Characters.isSpaceOrTab(s, i)` → `s.isSpaceOrTab(at: i)`;`find`/`findLineBreak`/`isBlank`/`hasNonSpace`/`skip*`/`skipBackwards`/`skipSpaceTab*` 同步迁移。`Characters` 静态方法保留为 deprecated 转发。
- **协议/基类方法改名(双层兼容,不破坏既有实现者)**:
  - `BlockParser.tryContinue(_:)` → 新增 `continueParsing(_:)`,默认实现转发旧方法;旧方法 deprecated。
  - `BlockParserFactory.tryStart(_:_:)` → 新增 `start(_:matched:)`,默认实现转发;旧方法 deprecated。
  - `InlineContentParser.tryParse` → `parse`(Beta 命名空间内,同模式)。
  - 框架内所有实现者(DocumentParser、各 block parser、扩展)迁移到新名字。
- **`OrderedMap` 下标化**:`map["attr"] = "v"` / `map["attr"]`;`put`/`get` deprecated。**实施偏差:移植版本无 `getKeySet`**(遍历键直接用 public `entries`),故未引入 `keys`;下标 setter 赋 nil 不表示移除(nil 值对应 HTML 裸属性,如 `<input disabled>`),移除用 `remove(_:)`。

### 4. 迁移与验证

- 框架内全部调用点迁移到新 API;**测试迁移到新 API**,另加小型 `DeprecationShimsTests` 锁定旧 API 转发行为不变(deprecation warning 不视为错误)。
- `MarkdownUIDemo` 迁移到新 API;`Architecture.md` 中的示例代码同步更新。
- 验证门槛:macOS `swift test` 全绿(615+)、iOS 模拟器 `xcodebuild test -only-testing:CommonMarkUITests` 全绿(141+)、`swift build` 无 deprecation warning 残留于框架自身代码。

## 风险与对策

- **面积大**(预计 100+ 文件):分阶段推进——①内部值类型与命名 ②门面 Configuration ③扩展 init ④测试/demo/文档迁移;每阶段跑全套测试。
- **协议改名破坏第三方实现者**:通过「新需求 + 默认转发实现 + 旧方法 deprecated」双层模式规避;deprecated shim 的行为由 DeprecationShimsTests 锁定。
- **enum 化 BlockContinue 的语义漂移**:迁移后逐路径核对 `-1` 哨兵读取点全部改为模式匹配。
