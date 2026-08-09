# commonmark-swift 完整移植实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 将 commonmark-java 0.30.1-SNAPSHOT 全部模块(核心 + 11 个扩展)忠实移植为 Swift SPM 包,spec.txt 652/652 通过,71 个 Java 单元测试全部移植通过。

**Architecture:** 与 Java 相同的分层架构:text 工具 → node AST(class 树 + Visitor 协议)→ parser 公共 API → 块解析 → 行内解析 → HTML/Markdown/Text 渲染器;SPM 多 target 与 Maven 模块一一对应。字符串位置采用 UTF-16 码元偏移语义。设计细节见 `docs/superpowers/specs/2026-08-09-commonmark-swift-port-design.md`。

**Tech Stack:** Swift 5.9 SPM 包(macOS 13+ / iOS 16+),XCTest,无第三方依赖。

**蓝本路径:** Java 源码位于 `../commonmark-java`(即 `/Users/meetyou/Documents/Markdown-java/commonmark-java`)。下文中 `JAVA_ROOT` 指该目录;`SWIFT_ROOT` 指 `/Users/meetyou/Documents/Markdown-java/commonmark-swift`。

---

## 移植约定(所有任务必须遵守)

1. **逐文件对应**:每个 Java 文件对应一个同名 Swift 文件。目录结构镜像 Java 包结构:
   - `org.commonmark.node` → `Sources/CommonMark/Node/`
   - `org.commonmark.parser` → `Sources/CommonMark/Parser/`
   - `org.commonmark.parser.block` → `Sources/CommonMark/Parser/Block/`
   - `org.commonmark.parser.beta` → `Sources/CommonMark/Parser/Beta/`
   - `org.commonmark.parser.delimiter` → `Sources/CommonMark/Parser/Delimiter/`
   - `org.commonmark.internal` → `Sources/CommonMark/Internal/`
   - `org.commonmark.internal.inline` → `Sources/CommonMark/Internal/Inline/`
   - `org.commonmark.internal.util` → `Sources/CommonMark/Internal/Util/`
   - `org.commonmark.internal.renderer` → `Sources/CommonMark/Internal/Renderer/`
   - `org.commonmark.renderer.{html,markdown,text}` → `Sources/CommonMark/Renderer/{Html,Markdown,Text}/`
   - `org.commonmark.text` → `Sources/CommonMark/Text/`
2. **先读源码再移植**:每个任务开始时,先完整阅读任务列出的 Java 源文件,然后逐类/逐方法移植。不得凭记忆编造 Java 行为。
3. **命名**:类型名保持相同(`HeadingParser` → `HeadingParser`);Java getter/setter 转为 Swift 属性(`getLevel()` → `var level: Int`);静态工厂 `X.create()`/`X.of(...)` 保留为静态方法;Builder 模式保留为嵌套 `final class Builder`,方法 `@discardableResult` 返回 `self`。
4. **访问级别**:Java public API → `public`;internal 包内实现 → `internal`(默认,不写访问修饰符);Java protected → `open`/`public` 按是否有子类在模块外决定(AST 节点类用 `open` 以允许扩展模块子类化)。
5. **UTF-16 语义**:所有解析位置/索引是 Int 型 UTF-16 码元偏移。字符串操作通过 Task 2 建立的 `String` 扩展(`utf16Count`、`charAt(_:)`、`utf16Substring(from:to:)`)进行,禁止直接用 `String.Index`/`Character` 计数改写算法逻辑。
6. **正则**:优先 Swift `Regex`;语义不完全对齐时用 `NSRegularExpression` 保持 Java 原语义。每个正则移植时在代码注释中保留 Java 原始 pattern 字符串。
7. **测试**:测试文件移植到 `Tests/CommonMarkTests/`,目录镜像 `commonmark/src/test/java/org/commonmark/`;测试类/方法名保持对应(`SourceLineTest` → `final class SourceLineTests: XCTestCase`,`testXxx` → `func testXxx()`)。JUnit `@Test` → XCTest 方法;AssertJ `assertThat(x).isEqualTo(y)` → `XCTAssertEqual(x, y)`。
8. **验证命令**:构建 `swift build`(在 SWIFT_ROOT 下);测试 `swift test` 或 `swift test --filter <TestClass>`。每个任务的"验证"步骤必须真实运行并确认输出。
9. **提交**:每个任务完成后提交。信息格式:`feat(core): <subject>` / `test(core): <subject>` / `feat(ext-<name>): <subject>`。工作目录即 SWIFT_ROOT git 仓库。
10. **YAGNI**:不移植 `ProfilingMain.java`、`SpecBenchmark.java`(JMH/Java 专用工具);不实现 `parseReader`(见设计文档 §5)。

---

## Phase 0:脚手架

### Task 1: SPM 包脚手架 + 资源拷贝

**Files:**
- Create: `Package.swift`
- Create: `Sources/CommonMark/Text/.gitkeep`(占位,后续任务填充)
- Create: `Tests/CommonMarkTests/.gitkeep`
- Create: `.gitignore`

- [ ] **Step 1: 写 Package.swift(仅核心 + 测试 target,后续任务逐步追加)**

```swift
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "commonmark-swift",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [
        .library(name: "CommonMark", targets: ["CommonMark"]),
    ],
    targets: [
        .target(
            name: "CommonMark",
            resources: [.copy("Resources/entities.txt")]
        ),
        .testTarget(
            name: "CommonMarkTests",
            dependencies: ["CommonMark"],
            resources: [.copy("Resources")]
        ),
    ]
)
```

- [ ] **Step 2: 拷贝资源文件**

```bash
mkdir -p Sources/CommonMark/Resources Tests/CommonMarkTests/Resources
cp "$JAVA_ROOT/commonmark/src/main/resources/org/commonmark/internal/util/entities.txt" Sources/CommonMark/Resources/
cp "$JAVA_ROOT/commonmark-test-util/src/main/resources/spec.txt" \
   "$JAVA_ROOT/commonmark-test-util/src/main/resources/gfm-spec.txt" \
   "$JAVA_ROOT/commonmark-test-util/src/main/resources/cmark-regression.txt" \
   "$JAVA_ROOT/commonmark-test-util/src/main/resources/commonmark.js-regression.txt" \
   Tests/CommonMarkTests/Resources/
```

验证:`diff` 源文件与目标文件无差异。

- [ ] **Step 3: 写 .gitignore**

```
.build/
.swiftpm/
*.xcodeproj
.DS_Store
```

- [ ] **Step 4: 验证构建**

Run: `swift build`
Expected: 成功(空 target 可构建)。若 SPM 抱怨空目录,确认 `.gitkeep` 已放入。

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "chore: SPM package scaffold with resources"
```

---

## Phase 1:Text 工具层

### Task 2: UTF-16 字符串基础设施 + Characters/CharMatcher/AsciiMatcher + CharactersTest

**Files:**
- Create: `Sources/CommonMark/Text/UTF16.swift`(String 扩展)
- Create: `Sources/CommonMark/Text/Characters.swift` ← `JAVA_ROOT/commonmark/src/main/java/org/commonmark/text/Characters.java`
- Create: `Sources/CommonMark/Text/CharMatcher.swift` ← `text/CharMatcher.java`
- Create: `Sources/CommonMark/Text/AsciiMatcher.swift` ← `text/AsciiMatcher.java`
- Test: `Tests/CommonMarkTests/text/CharactersTests.swift` ← `commonmark/src/test/java/org/commonmark/text/CharactersTest.java`

- [ ] **Step 1: 写 UTF16.swift(全包基础设施,先写测试再实现)**

```swift
import Foundation

extension String {
    /// UTF-16 码元数量,等价 Java String.length()
    var utf16Count: Int { utf16.count }

    /// 返回 UTF-16 码元偏移处的 Character,等价 Java charAt 的语义:
    /// 若偏移落在一个多码元字符内部(如代理对的一半),返回包含该偏移的完整 Character。
    /// 对 ASCII 比较而言与 Java char 比较行为一致(非 ASCII 字符不等于任何 ASCII char)。
    func charAt(_ utf16Offset: Int) -> Character {
        precondition(utf16Offset >= 0 && utf16Offset < utf16Count, "index out of range")
        let idx = utf16.index(utf16.startIndex, offsetBy: utf16Offset)
        if let charIdx = String.Index(idx, within: self) {
            return self[charIdx]
        }
        // 偏移落在字符中间(代理对后半):向上取包含它的字符
        let scalarIdx = String.Index(idx, within: self, offsetBy: 0, limitedBy: endIndex)
        // 实际上 String.Index(_:within:) 对 utf16 中间位置会舍入到字符边界;兜底:
        if let charIdx = scalarIdx { return self[charIdx] }
        return Character(Unicode.Scalar(utf16[idx])!)
    }

    /// 等价 Java substring(beginIndex, endIndex)(UTF-16 偏移)
    func utf16Substring(from begin: Int, to end: Int) -> String {
        precondition(begin >= 0 && end >= begin && end <= utf16Count, "range out of bounds")
        let s = utf16.index(utf16.startIndex, offsetBy: begin)
        let e = utf16.index(utf16.startIndex, offsetBy: end)
        return String(String.UnicodeScalarView(utf16[s..<e].compactMap { Unicode.Scalar($0) })) ?? ""
    }
}
```

注意:实现时先用下面的契约测试驱动,若 `String.Index(_:within:)` 的行为与注释假设不符,修正实现使测试通过(语义契约不变:偏移落在多码元字符内部时返回该完整字符;`utf16Substring` 对代理对边界截断时丢弃不完整码元,与 Java 行为差异仅在非法输入下出现,解析器不会产生这种调用)。

契约测试(写入 `Tests/CommonMarkTests/text/UTF16StringTests.swift`):
- `"abc".charAt(1) == "b"`,`"abc".utf16Count == 3`
- `"a\u{1F600}b".utf16Count == 4`;`charAt(1)`、`charAt(2)` 均返回 `"😀"`;`charAt(3) == "b"`
- `"a\u{1F600}b".utf16Substring(from: 1, to: 3) == "😀"`
- `"hello".utf16Substring(from: 1, to: 4) == "ell"`

- [ ] **Step 2: 运行契约测试确认失败 → 实现 → 通过**

Run: `swift test --filter UTF16StringTests`
Expected: 实现后 4 个用例全通过。

- [ ] **Step 3: 移植 CharactersTest(先失败)**

读 `commonmark/src/test/java/org/commonmark/text/CharactersTest.java`,逐方法移植到 `CharactersTests.swift`。

Run: `swift test --filter CharactersTests` → Expected: 编译失败(Characters 不存在)。

- [ ] **Step 4: 移植 Characters.swift / CharMatcher.swift / AsciiMatcher.swift 使测试通过**

关键映射:
- `Character.getType(codePoint)` 各常量 → `Unicode.Scalar.Properties.generalCategory`:DASH_PUNCTUATION→`.dashPunctuation`,START→`.openPunctuation`,END→`.closePunctuation`,CONNECTOR→`.connectorPunctuation`,OTHER→`.otherPunctuation`,INITIAL_QUOTE→`.initialPunctuation`,FINAL_QUOTE→`.finalPunctuation`,MATH_SYMBOL→`.mathSymbol`,CURRENCY_SYMBOL→`.currencySymbol`,MODIFIER_SYMBOL→`.modifierSymbol`,OTHER_SYMBOL→`.otherSymbol`,SPACE_SEPARATOR→`.spaceSeparator`
- `Character.isLetter(codePoint)` → generalCategory ∈ {`.lowercaseLetter`, `.uppercaseLetter`, `.titlecaseLetter`, `.modifierLetter`, `.otherLetter`}
- `isPunctuationCodePoint`/`isWhitespaceCodePoint` 的 Swift 签名:`static func isPunctuationCodePoint(_ c: Character) -> Bool`(取 `c.unicodeScalars` 单标量;Java 中 int codePoint → Swift Character,调用方来自 Scanner.peekCodePoint)
- `CharSequence` 参数 → `String` 参数 + UTF-16 Int 索引(BlockContent 兼容在 Task 8 处理:为接受 String 与 BlockContent 两种内容,定义 `internal protocol CharSequenceLike { var utf16Count: Int { get }; func charAt(_: Int) -> Character }`,`String` 与 `BlockContent` 都遵循;`Characters` 中接收内容的静态方法泛型化或协议化——以 Java 签名逐方法对应)
- `CharMatcher` 接口 → `protocol CharMatcher { func matches(_ c: Character) -> Bool }`,其静态工厂(`anyOf`/`is`/`noneOf` 等)→ `enum CharMatchers` 命名空间下的静态方法,或扩展 CharMatcher 的工厂结构体——保持调用点形态 `CharMatcher.anyOf(" \t")` 相近

Run: `swift test --filter "CharactersTests|UTF16StringTests"` → Expected: 全通过。

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat(core): text layer - UTF-16 helpers, Characters, CharMatcher, AsciiMatcher"
```

### Task 3: internal/util 基础(Parsing, Escaping, Html5Entities, LineReader)+ 测试

**Files:**
- Create: `Sources/CommonMark/Internal/Util/Parsing.swift` ← `internal/util/Parsing.java`
- Create: `Sources/CommonMark/Internal/Util/Escaping.swift` ← `internal/util/Escaping.java`
- Create: `Sources/CommonMark/Internal/Util/Html5Entities.swift` ← `internal/util/Html5Entities.java`
- Create: `Sources/CommonMark/Internal/Util/LineReader.swift` ← `internal/util/LineReader.java`
- Test: `Tests/CommonMarkTests/internal/util/EscapingTests.swift` ← `internal/util/EscapingTest.java`
- Test: `Tests/CommonMarkTests/internal/util/LineReaderTests.swift` ← `internal/util/LineReaderTest.java`

- [ ] **Step 1: 移植 EscapingTest 与 LineReaderTest(先失败)**

Run: `swift test --filter "EscapingTests|LineReaderTests"` → Expected: 编译失败。

- [ ] **Step 2: 移植四个工具类使测试通过**

要点:
- `Escaping`:`escapeHtml`/`percentEncodeUrl`/`escapeAllInLinkUrl` 等,注意 Java 用 `Pattern` 处保留原 pattern 注释;URL 编码用 `percentEncoded` 手动按字节处理(Java 按 UTF-8 字节百分号编码非保留字符,用 `String.utf8` 视图逐字节判断)
- `Html5Entities`:从 `Bundle.module.url(forResource: "entities", withExtension: "txt")` 懒加载 `[String: String]`;数字实体 `Character.toChars(codePoint)` → `Unicode.Scalar(codePoint).map(Character.init) ?? "\u{FFFD}"`(注意 Java 对非法 codePoint 抛 IllegalArgumentException 并捕获返回 U+FFFD,Swift 用可选值等价)
- `Parsing`:`Int` 解析、CDATA/E-mail/URI 等正则常量,逐个保留原 pattern 注释
- `LineReader`:逐行读取语义(\r\n/\r/\n 切分),与 Java 方法签名对应;Java 版基于 Reader 的流式读取 → Swift 版输入为 `String`(构造时传入完整字符串,内部按行产出,对外 API 与 Java 的 `readLine()` 循环消费模式一致)

Run: `swift test --filter "EscapingTests|LineReaderTests"` → Expected: 全通过。

- [ ] **Step 3: Commit**

```bash
git add -A && git commit -m "feat(core): internal util - Parsing, Escaping, Html5Entities, LineReader"
```

---

## Phase 2:Node AST 层

### Task 4: SourceSpan/SourceSpans + Node 基类 + Visitor/AbstractVisitor + 对应测试

**Files:**
- Create: `Sources/CommonMark/Node/SourceSpan.swift` ← `node/SourceSpan.java`
- Create: `Sources/CommonMark/Node/SourceSpans.swift` ← `node/SourceSpans.java`
- Create: `Sources/CommonMark/Node/Node.swift` ← `node/Node.java`
- Create: `Sources/CommonMark/Node/Visitor.swift` ← `node/Visitor.java`
- Create: `Sources/CommonMark/Node/AbstractVisitor.swift` ← `node/AbstractVisitor.java`
- Test: `Tests/CommonMarkTests/test/SourceSpanTests.swift` ← `test/SourceSpanTest.java`

- [ ] **Step 1: 移植 SourceSpanTest(先失败)**

- [ ] **Step 2: 实现 SourceSpan(值类型)**

```swift
public struct SourceSpan: Equatable {
    public let lineIndex: Int      // 0-based
    public let columnIndex: Int    // 0-based, UTF-16 码元
    public let inputIndex: Int     // 0-based, 整个输入的 UTF-16 码元偏移
    public let length: Int         // UTF-16 码元长度
    // of(...)、subSpan(_:_:)、addOffset(...)、include(...) 等静态/实例方法与 Java 一一对应
}
```

完整移植 Java 全部方法(含 `equals/hashCode/toString` → `Equatable`/`CustomStringConvertible`)。

- [ ] **Step 3: 实现 Node 基类与 Visitor**

```swift
open class Node {
    public internal(set) weak var parent: Node?
    public internal(set) var firstChild: Node?
    public internal(set) var lastChild: Node?
    public internal(set) var previous: Node?   // Java prev
    public internal(set) var next: Node?
    private var sourceSpansStorage: [SourceSpan]?

    open func accept(_ visitor: Visitor) { fatalError("subclass must override") }

    public func appendChild(_ child: Node) {
        child.unlink()
        child.parent = self
        if let last = lastChild {
            last.next = child
            child.previous = last
        } else {
            firstChild = child
        }
        lastChild = child
    }

    public func prependChild(_ child: Node) {
        child.unlink()
        child.parent = self
        if let first = firstChild {
            first.previous = child
            child.next = first
            firstChild = child
        } else {
            firstChild = child
            lastChild = child
        }
    }

    public func unlink() {
        if let prev = previous {
            prev.next = next
        } else if let parent = parent {
            parent.firstChild = next
        }
        if let nxt = next {
            nxt.previous = previous
        } else if let parent = parent {
            parent.lastChild = previous
        }
        parent = nil
        next = nil
        previous = nil
    }

    /// Inserts the `sibling` node after `self`.
    public func insertAfter(_ sibling: Node) {
        sibling.unlink()
        sibling.next = next
        if let after = sibling.next {
            after.previous = sibling
        }
        sibling.previous = self
        next = sibling
        sibling.parent = parent
        if sibling.next == nil {
            parent?.lastChild = sibling
        }
    }

    /// Inserts the `sibling` node before `self`.
    public func insertBefore(_ sibling: Node) {
        sibling.unlink()
        sibling.previous = previous
        if let before = sibling.previous {
            before.next = sibling
        }
        sibling.next = self
        previous = sibling
        sibling.parent = parent
        if sibling.previous == nil {
            parent?.firstChild = sibling
        }
    }

    /// 若 parser 开启了 includeSourceSpans 则为对应 source spans,否则为空数组
    public var sourceSpans: [SourceSpan] { sourceSpansStorage ?? [] }

    public func setSourceSpans(_ spans: [SourceSpan]) {
        sourceSpansStorage = spans.isEmpty ? nil : spans
    }

    public func addSourceSpan(_ span: SourceSpan) {
        if sourceSpansStorage == nil { sourceSpansStorage = [] }
        sourceSpansStorage!.append(span)
    }

    open var toStringAttributes: String { "" }  // Java protected toStringAttributes
}
```

注意 `parent` 用 `weak`(树所有权自根向下),`next`/`previous`/`firstChild`/`lastChild` 用强引用——与 Java 的引用语义等价且不产生循环泄漏(双向链表兄弟间成环:`firstChild` 强引用链向右,`previous` 若也强引用则最左节点与父形成父强→子强…安全的是:子节点间 `previous` 用 weak 也可;实现时统一:`parent` 与 `previous` 用 `weak`,`firstChild`/`lastChild`/`next` 强引用)。

`Visitor` 协议列出全部 `visit(_ node: Xxx)` 方法(Java Visitor 接口的每个 visit 重载 → Swift 用参数标签区分:`func visit(_ blockQuote: BlockQuote)`);`AbstractVisitor` → `extension Visitor { 全部为默认空实现 }`。**注意**:Java 的 `AbstractVisitor.visitChildren` 需要保留为协议扩展中的 `func visitChildren(_ parent: Node)` 默认实现(遍历 child 链表回调 accept);`Node` 的具体子类在此 Task 尚不存在,Visitor 协议中的 visit 方法引用的节点类型在 Task 5 创建——本 Task 先建协议骨架+`visitChildren`,Task 5 补齐全部 visit 方法。若编译顺序问题,可将 Visitor/AbstractVisitor 挪到 Task 5 一并完成(允许,但须在 Task 5 提交信息中注明)。

- [ ] **Step 4: 测试通过 + Commit**

Run: `swift test --filter SourceSpanTests` → Expected: 通过。
`git add -A && git commit -m "feat(core): node layer - SourceSpan, Node base, Visitor"`

### Task 5: Block 及全部具体节点 + DefinitionMap + Nodes + Delimited + Custom 节点

**Files:**(全部 ← `node/` 同名 Java 文件)
- Create: `Sources/CommonMark/Node/Block.swift`
- Create: `Sources/CommonMark/Node/BlockQuote.swift`、`BulletList.swift`、`Code.swift`、`CustomBlock.swift`、`CustomNode.swift`、`DefinitionMap.swift`、`Delimited.swift`、`Document.swift`、`Emphasis.swift`、`FencedCodeBlock.swift`、`HardLineBreak.swift`、`Heading.swift`、`HtmlBlock.swift`、`HtmlInline.swift`、`Image.swift`、`IndentedCodeBlock.swift`、`Link.swift`、`LinkReferenceDefinition.swift`、`ListBlock.swift`、`ListItem.swift`、`Nodes.swift`、`OrderedList.swift`、`Paragraph.swift`、`SoftLineBreak.swift`、`StrongEmphasis.swift`、`Text.swift`、`ThematicBreak.swift`
- Modify: `Sources/CommonMark/Node/Visitor.swift`(补齐全部 visit 方法)
- Test: `Tests/CommonMarkTests/test/AbstractVisitorTests.swift` ← `test/AbstractVisitorTest.java`
- Test: `Tests/CommonMarkTests/test/DelimitedTests.swift` ← `test/DelimitedTest.java`

- [ ] **Step 1: 移植 AbstractVisitorTest 与 DelimitedTest(先失败)**

- [ ] **Step 2: 逐类移植全部节点类**

要点:
- 每个具体节点的 `accept` → `visitor.visit(self)`;字段 → `public var`
- `Block` 的中间层(`getParent` 返回 Block 的便捷方法等)逐行对应
- `DefinitionMap`(泛型 + LinkedHashMap)→ `final class DefinitionMap<T>` 保序:内部 `[String: T]` + `[String]` 顺序数组,`keySet()` 等价物返回有序数组
- `Nodes`(静态工具,如 `getTextBetween` 等)→ `enum Nodes` 静态方法
- `Delimited` 接口 → `protocol Delimited { var openingDelimiter: String { get }; var closingDelimiter: String { get } }`
- `CustomNode`/`CustomBlock` → `open class`(扩展模块要子类化)

- [ ] **Step 3: 测试通过 + Commit**

Run: `swift test --filter "AbstractVisitorTests|DelimitedTests"` → Expected: 通过。
`git add -A && git commit -m "feat(core): node layer - all concrete AST nodes"`

---

## Phase 3:Parser 公共类型

### Task 6: SourceLine/SourceLines/Position/Scanner + 测试

**Files:**
- Create: `Sources/CommonMark/Parser/SourceLine.swift` ← `parser/SourceLine.java`
- Create: `Sources/CommonMark/Parser/SourceLines.swift` ← `parser/SourceLines.java`
- Create: `Sources/CommonMark/Parser/Beta/Position.swift` ← `parser/beta/Position.java`
- Create: `Sources/CommonMark/Parser/Beta/Scanner.swift` ← `parser/beta/Scanner.java`
- Test: `Tests/CommonMarkTests/test/SourceLineTests.swift` ← `test/SourceLineTest.java`
- Test: `Tests/CommonMarkTests/parser/beta/ScannerTests.swift` ← `parser/beta/ScannerTest.java`

- [ ] **Step 1: 移植 SourceLineTest 与 ScannerTest(先失败)**

- [ ] **Step 2: 实现 SourceLine/SourceLines**

```swift
public struct SourceLine {
    public let content: String
    public let sourceSpan: SourceSpan?

    public static func of(_ content: String, _ sourceSpan: SourceSpan?) -> SourceLine { ... }

    /// begin/end 为 UTF-16 码元偏移(与 Java 一致)
    public func substring(_ beginIndex: Int, _ endIndex: Int) -> SourceLine { /* 逐行对应 Java */ }
}
```

`SourceLines`:多行容器(`lines: [SourceLine]`,`addLine`、`getContent()` 用 "\n" 连接等,逐行对应)。

- [ ] **Step 3: 实现 Scanner(核心扫描器,UTF-16 语义)**

逐行移植 Java Scanner(283 行)全部方法:`peek()` → `Character`(END 用 `"\0"`,与 Java 相同——输入中的 NULL 会在 Task 8 DocumentParser 中被替换,`\0` 可安全作哨兵);`peekCodePoint()`/`peekPreviousCodePoint()` → `Character`(代理对拼合由 String/Character 天然完成,语义不变);`next()`、`next(_: Character)`、`next(_: String)`、`matchMultiple`、`match(CharMatcher)`、`whitespace()`、`find`、`position()`/`setPosition`、`getSource(_:_:)`。`checkPosition` 的 `IllegalArgumentException` → `preconditionFailure`。

- [ ] **Step 4: 测试通过 + Commit**

Run: `swift test --filter "SourceLineTests|ScannerTests"` → Expected: 通过。
`git add -A && git commit -m "feat(core): parser foundation - SourceLine(s), Position, Scanner"`

### Task 7: parser/block + parser/delimiter + parser/beta 接口层 + Extension/PostProcessor/IncludeSourceSpans/InlineParser 接口

**Files:**(全部 ← 对应 Java 文件,接口 → 协议)
- Create: `Sources/CommonMark/Extension.swift` ← `Extension.java`
- Create: `Sources/CommonMark/Parser/IncludeSourceSpans.swift` ← `parser/IncludeSourceSpans.java`(`OptionSet`)
- Create: `Sources/CommonMark/Parser/PostProcessor.swift` ← `parser/PostProcessor.java`
- Create: `Sources/CommonMark/Parser/InlineParser.swift`、`InlineParserContext.swift`、`InlineParserFactory.swift`
- Create: `Sources/CommonMark/Parser/Block/AbstractBlockParser.swift`、`AbstractBlockParserFactory.swift`、`BlockContinue.swift`、`BlockParser.swift`、`BlockParserFactory.swift`、`BlockStart.swift`、`MatchedBlockParser.swift`、`ParserState.swift`
- Create: `Sources/CommonMark/Parser/Delimiter/DelimiterProcessor.swift`、`DelimiterRun.swift`
- Create: `Sources/CommonMark/Parser/Beta/InlineContentParser.swift`、`InlineContentParserFactory.swift`、`InlineParserState.swift`、`LinkInfo.swift`、`LinkProcessor.swift`、`LinkResult.swift`、`ParsedInline.swift`

- [ ] **Step 1: 逐文件移植(纯接口/小值类型层,无独立测试;编译即验证)**

要点:
- `BlockContinue`/`BlockStart`:Java 是带静态工厂的接口 + 匿名实现 → Swift `public struct` 包装 internal 实现字段,静态方法 `none()`/`atIndex(_:)`/`atColumn(_:)`/`skipActiveBlockParser()` 等一一对应(读 `BlockContinue.java`、`BlockStart.java`、`BlockContinueImpl.java`、`BlockStartImpl.java` 确定字段与语义;Impl 类成为 struct 的存储)
- `DelimiterProcessor`:Java 默认方法(`getDelimiterUse` 等)→ 协议扩展默认实现;`process` 的泛型签名 → 协议方法
- `DelimiterRun` 接口 → 协议(minLength/length/originalLength/openers/closers 等只读属性)
- `ParsedInline` 接口 + `of(...)` 静态工厂 → 协议 + 全局/命名空间工厂函数(internal 实现 `ParsedInlineImpl` 在 Task 13)
- `LinkResult` 接口 + 静态工厂 → 协议 + 工厂(实现 `LinkResultImpl` 在 Task 13)
- `InlineParserState` 接口 → 协议(scanner()/includeSourceSpans() 等)

Run: `swift build` → Expected: 成功。

- [ ] **Step 2: Commit**

```bash
git add -A && git commit -m "feat(core): parser public API protocols (block/delimiter/beta)"
```

---

## Phase 4:块解析实现

### Task 8: DocumentParser 主体 + BlockContent + Definitions + DocumentBlockParser + ParagraphParser

**Files:**
- Create: `Sources/CommonMark/Internal/BlockContent.swift` ← `internal/BlockContent.java`(遵循 Task 2 定义的 `CharSequenceLike`)
- Create: `Sources/CommonMark/Internal/Definitions.swift` ← `internal/Definitions.java`
- Create: `Sources/CommonMark/Internal/DocumentBlockParser.swift` ← `internal/DocumentBlockParser.java`
- Create: `Sources/CommonMark/Internal/ParagraphParser.swift` ← `internal/ParagraphParser.java`
- Create: `Sources/CommonMark/Internal/DocumentParser.swift` ← `internal/DocumentParser.java`(637 行,核心驱动)
- Test: `Tests/CommonMarkTests/internal/DocumentParserTests.swift` ← `internal/DocumentParserTest.java`

- [ ] **Step 1: 移植 DocumentParserTest(先失败)**

注意:Java 测试直接构造 `DocumentParser`(internal 可见)。Swift:`@testable import CommonMark`。

- [ ] **Step 2: 移植 BlockContent/Definitions/DocumentBlockParser/ParagraphParser**

- `BlockContent`:多行 CharSequence(`lineCount`、`charAt` 跨行映射、`isSingleLine` 等),逐行对应;`StringBuilder` 用法 → `String +=`
- `Definitions`:链接引用定义收集器(`addLinkReferenceDefinition`/`addSourceSpan`/`getDefinitions` 等)
- `DocumentBlockParser`:根块(parser 为其内部类 `Factory` 等,Swift 用嵌套类型)
- `ParagraphParser`:持有 `BlockContent`,`closeBlock` 时触发引用定义解析回调(与 Java 相同的 `LinkReferenceDefinitionParser` 挂接点,本 Task 中该 parser 尚不存在——先用 `nil`/TODO 注释占位并在 Task 11 接入;**禁止跳过该挂接点**)

- [ ] **Step 3: 移植 DocumentParser**

逐行移植 637 行主体:`parse(String)`(NULL 替换 `\0`→`\u{FFFD}`、行切分)、`parseLine`/`openNewBlocks`/`finalize`/`processInlines` 框架(inline 阶段挂接 `InlineParserFactory`,Task 14 才存在——本 Task 定义好调用点并暂时注入"不做行内解析"的占位实现,Task 13/14 替换)、`includeSourceSpans` 处理、`maxOpenBlockParsers` 限制、SourceSpan 计算(全部 UTF-16 偏移)。

- [ ] **Step 4: 测试通过 + Commit**

Run: `swift test --filter DocumentParserTests` → Expected: 通过。
`git add -A && git commit -m "feat(core): block parsing - DocumentParser, BlockContent, Definitions"`

### Task 9: 简单块 parser 群(Heading/ThematicBreak/HtmlBlock/FencedCode/IndentedCode/BlockQuote)

**Files:**(全部 ← `internal/` 同名 Java 文件)
- Create: `Sources/CommonMark/Internal/HeadingParser.swift`(ATX + Setext 双逻辑)
- Create: `Sources/CommonMark/Internal/ThematicBreakParser.swift`
- Create: `Sources/CommonMark/Internal/HtmlBlockParser.swift`
- Create: `Sources/CommonMark/Internal/FencedCodeBlockParser.swift`
- Create: `Sources/CommonMark/Internal/IndentedCodeBlockParser.swift`
- Create: `Sources/CommonMark/Internal/BlockQuoteParser.swift`
- Test: `Tests/CommonMarkTests/test/HeadingParserTests.swift` ← `test/HeadingParserTest.java`
- Test: `Tests/CommonMarkTests/test/ThematicBreakParserTests.swift` ← `test/ThematicBreakParserTest.java`
- Test: `Tests/CommonMarkTests/test/FencedCodeBlockParserTests.swift` ← `test/FencedCodeBlockParserTest.java`

- [ ] **Step 1: 移植三个测试文件(先失败)**
- [ ] **Step 2: 移植六个块 parser,并在 DocumentParser 的默认工厂列表中按 Java 顺序注册(读 `DocumentParser.calculateBlockParserFactories` 与 `CORE_BLOCK_PARSER_FACTORIES` 确定顺序)**
- [ ] **Step 3: 测试通过 + Commit**

Run: `swift test --filter "HeadingParserTests|ThematicBreakParserTests|FencedCodeBlockParserTests"` → Expected: 通过。
`git add -A && git commit -m "feat(core): block parsers - heading, thematic break, html, fenced/indented code, block quote"`

### Task 10: ListBlockParser/ListItemParser

**Files:**
- Create: `Sources/CommonMark/Internal/ListBlockParser.swift` ← `internal/ListBlockParser.java`
- Create: `Sources/CommonMark/Internal/ListItemParser.swift` ← `internal/ListItemParser.java`
- Test: `Tests/CommonMarkTests/test/ListBlockParserTests.swift` ← `test/ListBlockParserTest.java`
- Test: `Tests/CommonMarkTests/test/ListTightLooseTests.swift` ← `test/ListTightLooseTest.java`

- [ ] **Step 1: 移植两个测试文件(先失败)**
- [ ] **Step 2: 移植两个 parser(列表的 content indent 计算、marker 匹配、tight/loose 判定逐行对应;`ListData`/`ListItemData` 等内部类 → 嵌套 struct)并注册进默认工厂列表**
- [ ] **Step 3: 测试通过 + Commit**

Run: `swift test --filter "ListBlockParserTests|ListTightLooseTests"` → Expected: 通过。
`git add -A && git commit -m "feat(core): block parsers - lists"`

### Task 11: LinkReferenceDefinitionParser

**Files:**
- Create: `Sources/CommonMark/Internal/LinkReferenceDefinitionParser.swift` ← `internal/LinkReferenceDefinitionParser.java`
- Modify: `Sources/CommonMark/Internal/ParagraphParser.swift`(接入引用定义解析挂接点,移除 Task 8 占位)
- Test: `Tests/CommonMarkTests/internal/LinkReferenceDefinitionParserTests.swift` ← `internal/LinkReferenceDefinitionParserTest.java`

- [ ] **Step 1: 移植测试(先失败)**
- [ ] **Step 2: 移植状态机(label → destination → title 逐阶段;`State` 枚举 → Swift enum)并接入 ParagraphParser.closeBlock**
- [ ] **Step 3: 测试通过 + Commit**

Run: `swift test --filter LinkReferenceDefinitionParserTests` → Expected: 通过。
`git add -A && git commit -m "feat(core): link reference definition parser"`

---

## Phase 5:行内解析实现

### Task 12: 行内基础设施(Bracket/Delimiter/分隔符处理器/LinkScanner)

**Files:**(全部 ← `internal/` 与 `internal/inline/` 同名 Java 文件)
- Create: `Sources/CommonMark/Internal/Bracket.swift`
- Create: `Sources/CommonMark/Internal/Delimiter.swift`
- Create: `Sources/CommonMark/Internal/StaggeredDelimiterProcessor.swift`
- Create: `Sources/CommonMark/Internal/Inline/EmphasisDelimiterProcessor.swift`、`AsteriskDelimiterProcessor.swift`、`UnderscoreDelimiterProcessor.swift`
- Create: `Sources/CommonMark/Internal/Util/LinkScanner.swift` ← `internal/util/LinkScanner.java`
- Test: `Tests/CommonMarkTests/test/DelimiterProcessorTests.swift` ← `test/DelimiterProcessorTest.java`

- [ ] **Step 1: 移植 DelimiterProcessorTest(先失败;该测试涉及自定义 delimiter 注册,依赖 InlineParser 公共装配——若装配尚不存在导致测试无法编译,允许把测试中与 Parser 装配相关的部分暂缓到 Task 14 后启用,先移植纯 Delimiter 语义部分;但必须在 Task 14 的任务中列出"启用 DelimiterProcessorTests 完整内容"检查项)**
- [ ] **Step 2: 逐文件移植**

要点:
- `Delimiter`:双向链表节点(cc 字段 → `Character` 等)
- `Bracket`:链接/图片括号栈节点(静态工厂 `link`/`image`)
- `StaggeredDelimiterProcessor`:多个 DelimiterProcessor 按长度错开匹配(`add`/`findProcessor` 逻辑逐行对应)
- `EmphasisDelimiterProcessor` + 两个具体处理器(`processEmphasis`、multiCloser/opener 管理)
- `LinkScanner`:`scanLinkDestination`/`scanLinkTitle`/`scanLinkLabelContent` 含括号平衡,逐行对应

- [ ] **Step 3: 构建通过 + Commit**

Run: `swift build` → Expected: 成功。
`git add -A && git commit -m "feat(core): inline infra - brackets, delimiters, link scanner"`

### Task 13: InlineParserImpl + 核心 inline parsers + CoreLinkProcessor

**Files:**(全部 ← `internal/inline/` 与 `internal/` 同名 Java 文件)
- Create: `Sources/CommonMark/Internal/InlineParserContextImpl.swift`
- Create: `Sources/CommonMark/Internal/InlineParserImpl.swift`(1173 行,行内解析核心,逐行移植)
- Create: `Sources/CommonMark/Internal/Inline/AutolinkInlineParser.swift`、`BackslashInlineParser.swift`、`BackticksInlineParser.swift`、`EntityInlineParser.swift`、`HtmlInlineParser.swift`
- Create: `Sources/CommonMark/Internal/Inline/CoreLinkProcessor.swift`、`LinkResultImpl.swift`、`ParsedInlineImpl.swift`
- Modify: `Sources/CommonMark/Internal/DocumentParser.swift`(行内解析挂接点接入真实 InlineParserImpl,移除占位)
- Test: `Tests/CommonMarkTests/test/HtmlInlineParserTests.swift` ← `test/HtmlInlineParserTest.java`
- Test: `Tests/CommonMarkTests/parser/InlineContentParserTests.swift` ← `parser/InlineContentParserTest.java`

- [ ] **Step 1: 移植两个测试文件(先失败)**
- [ ] **Step 2: 移植 InlineParserContextImpl 与各 inline parser**

要点:
- `InlineParserImpl`:分隔符字符分发(`delimiterProcessors`/`linkMarkers` 装配)、`parseText` 合并相邻 Text 节点、`processDelimiterProcessors`/`processBrackets`、`parseLinkDestination` 等全部逐行对应;`maxInlineNesting` 限制逻辑保留
- `calculateDelimiterProcessors`/`calculateLinkProcessors` 等装配逻辑对应 Java `InlineParserFactoryImpl` 内部类
- `EntityInlineParser` → 调 `Html5Entities`;`AutolinkInlineParser` 用 Parsing 中的 URI/EMAIL pattern;`HtmlInlineParser` 的 HTML 标签 pattern(读 `Parsing.java` 中 `HTML_TAG_PATTERN` 等,NSRegularExpression 兜底保语义)

- [ ] **Step 3: 测试通过 + Commit**

Run: `swift test --filter "HtmlInlineParserTests|InlineContentParserTests"` → Expected: 通过。
`git add -A && git commit -m "feat(core): inline parsing - InlineParserImpl, core inline parsers, link processing"`

---

## Phase 6:公共 Parser + 渲染器

### Task 14: Parser 公共类 + InlineParserFactory 默认实现

**Files:**
- Create: `Sources/CommonMark/Parser/Parser.swift` ← `parser/Parser.java`(412 行,含 Builder、inline parser factory 装配逻辑)
- Test: `Tests/CommonMarkTests/test/ParserTests.swift` ← `test/ParserTest.java`
- Test: `Tests/CommonMarkTests/test/BlockParserFactoryTests.swift` ← `test/BlockParserFactoryTest.java`
- Test: `Tests/CommonMarkTests/test/InlineParserContextTests.swift` ← `test/InlineParserContextTest.java`

- [ ] **Step 1: 移植三个测试文件(先失败)**
- [ ] **Step 2: 移植 Parser(含 `Builder`:`customBlockParserFactory`/`customInlineContentParserFactory`/`customDelimiterProcessor`/`customLinkProcessor`/`linkMarker`/`enabledBlockTypes`/`inlineParserFactory`/`postProcessor`/`includeSourceSpans`/`maxOpenBlockParsers`/`maxInlineNesting`/`extensions`;`extensions` 应用顺序与 Java 一致——读 Java Builder 源码逐方法对应)**

里程碑:`Parser.builder().build().parse("# Hi")` 产出完整 AST。

- [ ] **Step 3: 启用 Task 12 暂缓的 DelimiterProcessorTests 完整内容,确认通过**
- [ ] **Step 4: 测试通过 + Commit**

Run: `swift test --filter "ParserTests|BlockParserFactoryTests|InlineParserContextTests|DelimiterProcessorTests"` → Expected: 通过。
`git add -A && git commit -m "feat(core): public Parser with builder and extension wiring"`

### Task 15: HTML 渲染器

**Files:**
- Create: `Sources/CommonMark/Internal/Renderer/NodeRendererMap.swift` ← `internal/renderer/NodeRendererMap.java`
- Create: `Sources/CommonMark/Renderer/Renderer.swift` ← `renderer/Renderer.java`
- Create: `Sources/CommonMark/Renderer/NodeRenderer.swift` ← `renderer/NodeRenderer.java`
- Create: `Sources/CommonMark/Renderer/Html/HtmlRenderer.swift`(319 行,含 Builder)
- Create: `Sources/CommonMark/Renderer/Html/CoreHtmlNodeRenderer.swift`
- Create: `Sources/CommonMark/Renderer/Html/HtmlWriter.swift`
- Create: `Sources/CommonMark/Renderer/Html/HtmlNodeRendererContext.swift`、`HtmlNodeRendererFactory.swift`、`AttributeProvider.swift`、`AttributeProviderContext.swift`、`AttributeProviderFactory.swift`、`UrlSanitizer.swift`、`DefaultUrlSanitizer.swift`
- Test: `Tests/CommonMarkTests/test/HtmlRendererTests.swift` ← `test/HtmlRendererTest.java`

- [ ] **Step 1: 移植 HtmlRendererTest(先失败;测试依赖文本渲染器处暂缓对应方法,Task 17 后启用——在 Task 17 列出检查项)**
- [ ] **Step 2: 逐文件移植**

要点:`CoreHtmlNodeRenderer` 每个 visit 输出与 Java 逐字节一致(读 Java 源码确认每处 `raw`/`text`、`tag` 属性顺序);`HtmlWriter` 的 `tag` 重载与行缓冲;`DefaultUrlSanitizer` 协议白名单(data:image 等);URL sanitizing 默认**开启**与否与 Java 0.30 行为一致(读 `HtmlRenderer.Builder` 默认值)。

- [ ] **Step 3: 测试通过 + Commit**

Run: `swift test --filter HtmlRendererTests` → Expected: 通过。
`git add -A && git commit -m "feat(core): HTML renderer"`

### Task 16: Markdown 渲染器

**Files:**(全部 ← `renderer/markdown/` 同名 Java 文件)
- Create: `Sources/CommonMark/Renderer/Markdown/MarkdownRenderer.swift`、`CoreMarkdownNodeRenderer.swift`、`MarkdownWriter.swift`、`MarkdownNodeRendererContext.swift`、`MarkdownNodeRendererFactory.swift`
- Test: `Tests/CommonMarkTests/renderer/markdown/MarkdownRendererTests.swift` ← `renderer/markdown/MarkdownRendererTest.java`

- [ ] **Step 1: 移植测试(先失败)**
- [ ] **Step 2: 逐文件移植(OrderedList 起始号、列表标记风格等细节读 Java 源码对应)**
- [ ] **Step 3: 测试通过 + Commit**

Run: `swift test --filter MarkdownRendererTests` → Expected: 通过。
`git add -A && git commit -m "feat(core): Markdown renderer"`

### Task 17: Text 渲染器

**Files:**(全部 ← `renderer/text/` 同名 Java 文件)
- Create: `Sources/CommonMark/Renderer/Text/TextContentRenderer.swift`、`CoreTextContentNodeRenderer.swift`、`TextContentWriter.swift`、`TextContentNodeRendererContext.swift`、`TextContentNodeRendererFactory.swift`、`LineBreakRendering.swift`
- Test: `Tests/CommonMarkTests/test/TextContentRendererTests.swift` ← `test/TextContentRendererTest.java`
- Test: `Tests/CommonMarkTests/test/TextContentWriterTests.swift` ← `test/TextContentWriterTest.java`

- [ ] **Step 1: 移植两个测试(先失败)**
- [ ] **Step 2: 逐文件移植(LineBreakRendering 四种模式逐行对应)**
- [ ] **Step 3: 启用 Task 15 暂缓的 HtmlRendererTests 中文本渲染相关方法,确认通过**
- [ ] **Step 4: 测试通过 + Commit**

Run: `swift test --filter "TextContentRendererTests|TextContentWriterTests|HtmlRendererTests"` → Expected: 通过。
`git add -A && git commit -m "feat(core): Text content renderer"`

---

## Phase 7:Spec 验证

### Task 18: CommonMarkTestUtil + SpecCoreTest → spec.txt 652/652

**Files:**
- Modify: `Package.swift`(追加 `CommonMarkTestUtil` target 与对 `CommonMarkTests` 的依赖)
- Create: `Sources/CommonMarkTestUtil/Example.swift` ← `testutil/example/Example.java`
- Create: `Sources/CommonMarkTestUtil/ExampleReader.swift` ← `testutil/example/ExampleReader.java`
- Create: `Sources/CommonMarkTestUtil/TestResources.swift` ← `testutil/TestResources.java`(返回 `Bundle` 资源 URL——注意资源在 `CommonMarkTests` bundle 中,TestResources 需提供 bundle 查找)
- Create: `Sources/CommonMarkTestUtil/Asserts.swift` ← `testutil/Asserts.java`(`assertRendering(source, expected, actual)`:将 source 附在期望/实际值后便于报错,tab 显示为 `→`(U+2192)后做精确相等比较——无 normalize 逻辑,逐行对应)
- Create: `Sources/CommonMarkTestUtil/CoreRenderingTestCase.swift` ← `test/CoreRenderingTestCase.java`(在 test-util 或测试 target 内,按 Java 归属)
- Test: `Tests/CommonMarkTests/test/SpecCoreTests.swift` ← `test/SpecCoreTest.java`
- Test: `Tests/CommonMarkTests/test/SpecCrLfCoreTests.swift` ← `test/SpecCrLfCoreTest.java`

- [ ] **Step 1: 移植 ExampleReader/Example/TestResources/Asserts**

XCTest 无参数化测试,采用"每个测试方法遍历全部示例、逐例断言"模式:

```swift
final class SpecCoreTests: XCTestCase {
    static let parser = Parser.builder().build()
    // spec 说明 URL-escaping 可选,但示例假定启用
    static let renderer = HtmlRenderer.builder().percentEncodeUrls(true).build()

    func testHtmlRendering() {
        let examples = ExampleReader.readExamples(TestResources.spec)
        for example in examples {
            let actual = SpecCoreTests.renderer.render(SpecCoreTests.parser.parse(example.source))
            Asserts.assertRendering(example.source, expected: example.html, actual: actual)
        }
    }

    func testTextNodesContiguous() { /* 移植 Java 同方法 */ }
}
```

`Asserts.assertRendering` 内部用 `XCTAssertEqual` 并在失败信息中包含 example number/section/source。

- [ ] **Step 2: 运行 spec 测试**

Run: `swift test --filter SpecCoreTests`
Expected: **652 个示例全部通过**。这是整个移植的核心验收门。若失败:逐例分析失败模式,回到对应 parser/renderer 修正(常见坑:UTF-16 偏移、正则语义、delimiter 链表顺序、列表 indent)。

- [ ] **Step 3: 移植 SpecCrLfCoreTest(\r\n/\r 输入变体)并通过**
- [ ] **Step 4: Commit**

```bash
git add -A && git commit -m "test(core): spec test harness - spec.txt 652/652 green"
```

### Task 19: 回归与特殊输入测试

**Files:**
- Test: `Tests/CommonMarkTests/test/RegressionTests.swift` ← `test/RegressionTest.java`(用 cmark-regression.txt + commonmark.js-regression.txt)
- Test: `Tests/CommonMarkTests/test/SpecialInputTests.swift` ← `test/SpecialInputTest.java`
- Test: `Tests/CommonMarkTests/test/PathologicalTests.swift` ← `test/PathologicalTest.java`

- [ ] **Step 1: 逐文件移植并通过(PathologicalTest 含性能/栈深度用例;Java 用超时断言,Swift 用 `measure` 不适用——直接执行,若栈溢出风险来自递归,确认移植实现与 Java 相同的迭代式算法,不改算法)**

Run: `swift test --filter "RegressionTests|SpecialInputTests|PathologicalTests"` → Expected: 通过。

- [ ] **Step 2: Commit**

```bash
git add -A && git commit -m "test(core): regression, special input, pathological tests"
```

---

## Phase 8:核心剩余单元测试

### Task 20: test/ 目录剩余测试组 A(SourceSpan 精确验收)

**Files:**(全部 ← `test/` 同名 Java 文件)
- Test: `Tests/CommonMarkTests/test/SourceSpanRenderer.swift`(`SourceSpanRenderer.java` 测试辅助类)
- Test: `Tests/CommonMarkTests/test/SourceSpansTests.swift`
- Test: `Tests/CommonMarkTests/test/LinkReferenceDefinitionNodeTests.swift`

- [ ] **Step 1: 移植并通过(`SourceSpansTest` 精确校验 UTF-16 行列号——这是 UTF-16 语义决策的验收测试,必须全过)**

Run: `swift test --filter "SourceSpansTests|LinkReferenceDefinitionNodeTests"` → Expected: 通过。

- [ ] **Step 2: Commit** — `git add -A && git commit -m "test(core): source spans and link reference node tests"`

### Task 21: test/ 目录剩余测试组 B(收尾,枚举如下无遗漏)

**Files:**(全部 ← 对应 Java 文件)
- Test: `Tests/CommonMarkTests/test/UsageExampleTests.swift` ← `test/UsageExampleTest.java`
- Test: `Tests/CommonMarkTests/test/Nodes.swift` ← `test/Nodes.java`(测试辅助类,读源码确认角色后对应移植)
- Test: `Tests/CommonMarkTests/renderer/markdown/SpecMarkdownRendererTests.swift` ← `renderer/markdown/SpecMarkdownRendererTest.java`(用 spec.txt 做 Markdown 往返渲染验证)
- Test: `Tests/CommonMarkTests/parser/beta/LinkProcessorTests.swift` ← `parser/beta/LinkProcessorTest.java`

- [ ] **Step 1: 移植并通过**

Run: `swift test` → Expected: 核心全部测试通过。

- [ ] **Step 2: 核对清单:`commonmark/src/test/java` 下 38 个测试文件(除 ProfilingMain/SpecBenchmark)全部有对应 Swift 文件,无遗漏。完整清单核对:CharactersTest、EscapingTest、LineReaderTest、SourceSpanTest、AbstractVisitorTest、DelimitedTest、SourceLineTest、ScannerTest、DocumentParserTest、HeadingParserTest、ThematicBreakParserTest、FencedCodeBlockParserTest、ListBlockParserTest、ListTightLooseTest、LinkReferenceDefinitionParserTest、DelimiterProcessorTest、HtmlInlineParserTest、InlineContentParserTest、ParserTest、BlockParserFactoryTest、InlineParserContextTest、HtmlRendererTest、MarkdownRendererTest、TextContentRendererTest、TextContentWriterTest、SpecCoreTest、SpecCrLfCoreTest、RegressionTest、SpecialInputTest、PathologicalTest、SourceSpansTest、LinkReferenceDefinitionNodeTest、UsageExampleTest、SpecMarkdownRendererTest、LinkProcessorTest、CoreRenderingTestCase(辅助)、Nodes(辅助)、SourceSpanRenderer(辅助)**

- [ ] **Step 3: Commit** — `git add -A && git commit -m "test(core): remaining core unit tests"`

---

## Phase 9:扩展模块(每个扩展独立任务;Simple→Complex;彼此独立可并行)

**通用步骤(每个扩展任务都执行,下面不再重复):**
1. 读 `JAVA_ROOT/commonmark-ext-<name>/src/main/java/**` 全部源文件
2. `Package.swift` 追加 `.target(name: "CommonMarkExt<X>", dependencies: ["CommonMark"])` 与 `.testTarget(name: "CommonMarkExt<X>Tests", dependencies: ["CommonMarkExt<X>", "CommonMarkTestUtil"], resources: [...])`(若该扩展 test 目录有 resources 则拷贝)
3. 逐文件移植 main 源码到 `Sources/CommonMarkExt<X>/`(镜像 Java 包结构,目录去掉 `org.commonmark.ext` 前缀层级,保持剩余结构)
4. 逐文件移植 `src/test/java/**` 到 `Tests/CommonMarkExt<X>Tests/`
5. `swift test --filter CommonMarkExt<X>Tests` 全通过
6. Commit:`feat(ext-<name>): port <name> extension with tests`

### Task 24: gfm-strikethrough

**Files:** ← `commonmark-ext-gfm-strikethrough/`(main 5 文件,test 3 文件)
- `Strikethrough.java`、`StrikethroughExtension.java`、`internal/StrikethroughDelimiterProcessor.java`、`internal/Strikethrough{Html,Markdown,TextContent}NodeRenderer.java` → `Sources/CommonMarkExtGFMStrikethrough/`
- test:`StrikethroughSpecTest`(用 gfm-spec.txt 过滤 "strikethrough")、`StrikethroughTest` 等

### Task 25: ins

**Files:** ← `commonmark-ext-ins/`(main 7 文件,test 2 文件)→ `Sources/CommonMarkExtIns/`。机制同 strikethrough(DelimiterProcessor)。

### Task 26: heading-anchor

**Files:** ← `commonmark-ext-heading-anchor/`(main 4 文件,test 2 文件)→ `Sources/CommonMarkExtHeadingAnchor/`。机制:AttributeProvider;`IdGenerator` 逐行移植(规范化规则)。

### Task 27: task-list-items

**Files:** ← `commonmark-ext-task-list-items/`(main 6 文件,test 2 文件)→ `Sources/CommonMarkExtTaskListItems/`。机制:PostProcessor 改写 ListItem + 渲染复选框。

### Task 28: image-attributes

**Files:** ← `commonmark-ext-image-attributes/`(main 5 文件,test 1 文件)→ `Sources/CommonMarkExtImageAttributes/`。机制:InlineContentParser 解析 `{...}` 属性。

### Task 29: autolink

**Files:** ← `commonmark-ext-autolink/`(main 3 文件,test 1 文件)→ `Sources/CommonMarkExtAutolink/`。机制:PostProcessor 扫描 Text 节点做 URL/email 自动链接(`AutolinkType`、URL 模式移植,注意其正则用 NSRegularExpression 保语义)。

### Task 30: yaml-front-matter

**Files:** ← `commonmark-ext-yaml-front-matter/`(main 8 文件,test 7 文件)→ `Sources/CommonMarkExtYAMLFrontMatter/`。机制:自定义 BlockParser(`FrontMatterParser`)+ `YamlSubsetParser`(简易 YAML 子集逐行移植)+ `YamlFrontMatterVisitor`。

### Task 31: gfm-tables

**Files:** ← `commonmark-ext-gfm-tables/`(main 11 文件,test 4 文件)→ `Sources/CommonMarkExtGFMTables/`。机制:BlockParser 拦截段落行(`TableBlockParser`)、单元格切分与对齐、`TablesSpecTest`(gfm-spec.txt 过滤 "table")。

### Task 32: gfm-alerts

**Files:** ← `commonmark-ext-gfm-alerts/`(main 7 文件,test 6 文件)→ `Sources/CommonMarkExtGFMAlerts/`。机制:BlockQuote 变体 BlockParser + 三种渲染器;注意 test resources 若有则拷贝。

### Task 33: footnotes

**Files:** ← `commonmark-ext-footnotes/`(main 全部文件,test 3 文件)→ `Sources/CommonMarkExtFootnotes/`。机制最复杂:块级 footnote 定义 parser + 行内 `[^]` 引用 + PostProcessor 编号排序 + 渲染器。逐文件读 Java 源码移植。

### Task 34: 最终验收

- [ ] **Step 1: 全量测试**

Run: `swift test`(SWIFT_ROOT)
Expected: 全部 target 全绿:spec.txt 652/652、gfm-spec(tables/strikethrough 子集)、回归文件、全部移植单元测试。

- [ ] **Step 2: 核对 Java 源文件清单无遗漏**

Run: 对比 `JAVA_ROOT/commonmark*/src/main/java` 下应移植文件清单(135 核心 + 各扩展 main 文件)与 `Sources/` 下 Swift 文件,确认一一对应。

- [ ] **Step 3: Commit** — `git add -A && git commit -m "chore: final acceptance - all modules green"`

---

## Self-Review 记录

- Spec §1 范围:核心(Tasks 2-23)、test-util(Task 18)、11 扩展(Tasks 24-33)、测试资源(Task 1 Step 2)→ 全覆盖;android-test/integration-test 按 spec 排除
- Spec §4 类型映射:Task 2(UTF-16/Characters)、Task 4(Node/SourceSpan)、Task 7(协议层)落实
- Spec §5 解析管线:Tasks 8-13
- Spec §6 渲染器:Tasks 15-17
- Spec §7 扩展机制:Task 7(协议)+ Task 14(装配)+ Tasks 24-33
- Spec §8 错误处理:约定 4/5 + 各任务 preconditionFailure 映射
- Spec §9 测试:Tasks 2-3 工具测试、6/8-11/13-17 各层测试、18-19 spec/回归、20-21 剩余单测
- Spec §10 顺序:Phase 编号即顺序;扩展阶段(Phase 9)任务互相独立,可并行
- 有意偏差(与 spec §5 一致):不移植 parseReader、ProfilingMain、SpecBenchmark
