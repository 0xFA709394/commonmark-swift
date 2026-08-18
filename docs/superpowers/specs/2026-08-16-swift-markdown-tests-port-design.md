# swift-markdown 测试用例融合设计

**日期:** 2026-08-16
**状态:** 已确认(用户逐节批准)

## 目标

参考 `Tests_swift-markdown/`(Apple swift-markdown 的 42 个测试文件、6828 行、279 个测试方法),将其中**概念可映射**的测试用例按 commonmark-swift(commonmark-java 移植)的 API 改写,融合进本仓库现有测试体系,提升 Node/Visitor/解析/渲染层的单元级覆盖。

## 已确认的关键决策

| 决策点 | 结论 |
|---|---|
| 融合范围 | 仅概念可映射部分;swift-markdown 专有概念(RawMarkup/ID 系统/BlockDirective/Doxygen/SymbolLink/Aside/InlineAttributes/增量解析/性能基准)跳过并留档 |
| 归置方式 | 按主题归入现有 target:核心 → `Tests/CommonMarkTests/Ported/`;表格 → `Tests/CommonMarkExtGFMTablesTests/`;不新建 test target |
| 转储断言 | `debugDescription()` 树形转储断言一律改写为结构化断言(节点类型层级 + 属性 + 文本),不引入转储设施 |
| 性能测试 | 不移植 |
| 产物形式 | 全新测试文件;不改写任何现有测试;不新增生产代码 |

## 目录与署名约定

```
Tests/CommonMarkTests/Ported/
├── SwiftMarkdownNodeTests.swift        # Block/Inline 节点属性与构造
├── SwiftMarkdownTreeTests.swift        # 树导航/编辑/容器操作
├── SwiftMarkdownParsingTests.swift     # 解析行为(Backtick/多行链接/SourceLocation/Document)
├── SwiftMarkdownVisitorTests.swift     # Walker 全遍历 + Rewriter 改写
├── SwiftMarkdownRendererTests.swift    # plainText(TextContentRenderer) + formatter(MarkdownRenderer)
└── Resources/Everything.md             # 共享 fixture(从 swift-markdown 拷贝)

Tests/CommonMarkExtGFMTablesTests/SwiftMarkdownTableTests.swift
```

- 文件头统一注明:`// 参考自 Apple swift-markdown(Apache-2.0)的 <原文件名> 测试,按 commonmark-swift API 改写;不可映射的用例见 docs/superpowers/specs/2026-08-16-swift-markdown-tests-port-design.md 附录。`
- 类名沿用 `XxxTests`(已确认与现有类无冲突);方法名保留原测试方法名;每个测试方法上方注释标明来源文件+方法名。
- Everything.md 拷入 `Tests/CommonMarkTests/Resources/`(SPM 已配置 `.copy("Resources")`);结构比较等辅助写成测试文件私有 helper,不动 CommonMarkTestUtil。

## API 映射速查表

| swift-markdown | 本仓库 |
|---|---|
| `Document(parsing:)` | `Parser.builder().build().parse(_:)`(需扩展处用对应 extension builder) |
| `Image(source:title:)` / `image.source` | `Image(destination, title)` / `image.destination` |
| `rawHTML`(HTMLBlock/InlineHTML) | `literal`(HtmlBlock/HtmlInline) |
| `code`(InlineCode)、`language`(CodeBlock) | `literal`、`info`(FencedCodeBlock) |
| `child(at:)`/`child(through:)` | `TestNodes.getChildren` / `TestNodes.find`(已有) |
| `children`/`childCount` | `firstChild` + `next` 迭代计数 |
| `MarkupWalker`(`defaultVisit`+`descendInto`) | `AbstractVisitor`(默认即 visitChildren) |
| `MarkupRewriter`(返回新树) | Visitor 遍历 + `unlink()`/`appendChild`/`literal=` 原地编辑 |
| `plainText` 属性 | `TextContentRenderer.builder().build().render(node)` |
| `MarkupFormatter` | `MarkdownRenderer.builder().build().render(node)`(期望串按本仓库实际输出调整) |
| SourceLocation(1基行、UTF-8 字节列) | SourceSpan(0基 lineIndex、UTF-16 码元列)——数值全部重写 |
| `isIdentical` / 值语义"原节点不变" / COW | 跳过(class 节点引用语义,行为相反) |

## 验证标准

- 新增测试全部通过;既有 568(macOS `swift test`)+ iOS 模拟器全量测试零回归。
- 移植中若发现本仓库与 CommonMark 规范行为不一致,记为疑似 bug 列出(不擅自改生产代码),由用户裁决。

## 附录:42 文件逐条处置(279 个测试方法)

统计:【可移植】4 文件、【部分可移植】26 文件、【不可移植】12 文件;预计产出约 130–150 个测试方法。

### Base/

| 文件 | 判定 | 处置 |
|---|---|---|
| AtomicCounterTests | 跳过 | ID 生成器,无对应概念 |
| HierarchyTests | 部分(2/4) | 移植 testRoot/testRootSelf(parent 链上溯);COW 脊柱复制跳过 |
| MarkupIdentifierTests | 跳过 | ID 编号方案 |
| MarkupTests | 部分(9/19) | 移植树导航 + testRangeParsed(0 基断言);child(through:)/RawMarkup 元数据用例跳过 |
| ParsedRangePreservedAfterEditing | 部分 | 移植"重挂载子树保留 SourceSpan"(手动编辑重写);编辑账本语义跳过 |
| PlainTextConvertibleMarkupTests | 部分(8/11) | → TextContentRenderer;InlineCode 反引号/SoftBreak 空格/CustomInline 跳过 |
| RawMarkupTests | 跳过 | RawMarkup 层 |
| RawMarkupToMarkupTests | 跳过 | RawMarkup 转换层 |
| StableIdentifierTests | 跳过 | isIdentical/ID 稳定性 |

### Block Nodes/

| 文件 | 判定 | 处置 |
|---|---|---|
| CodeBlockTests | 部分(1/2) | info/literal 读写;isIdentical 跳过 |
| DocumentTests | 部分 | 文件解析(testParseURL 概念);dump 断言改写 |
| HeadingTests | 部分 | level 读写;同值赋值 COW 语义跳过 |
| HTMLBlockTests | 部分 | literal 读写;isIdentical 跳过 |
| ParagraphTests | 部分 | 插入/替换/删除 → 编辑 API 组合;ID 稳定性/值语义跳过 |
| TableTests | 部分(~3/6)→ **GFMTables target** | 基本表格结构/导航;colspan/rowspan、setRows、值语义跳过 |

### Infrastructure/

| 文件 | 判定 | 处置 |
|---|---|---|
| SourceLocationTests | 部分 | 概念对应;数值重写(1基UTF-8列 → 0基UTF-16码元) |

### Inline Nodes/

| 文件 | 判定 | 处置 |
|---|---|---|
| ImageTests | 大部分(2.5/3) | source→destination、title 读写与解析;dump/isIdentical 跳过 |
| InlineAttributesTests | 跳过 | DocC 属性文本专有节点 |
| InlineCodeTests | 部分 | literal 读写;isIdentical 跳过 |
| InlineHTMLTests | 部分 | literal 读写;isIdentical 跳过 |
| LineBreakTests | 大部分(4/5) | 硬换行构造与两空格/反斜杠解析;withoutSoftBreaks API 跳过 |
| LinkTests | 部分(3/4) | destination/title 读写与解析;isAutolink/dump 跳过 |
| SoftBreakTests | 全(1) | SoftLineBreak 构造冒烟 |
| SymbolLinkTests | 跳过 | 专有节点 |
| TextTests | 部分 | literal 读写;isIdentical 跳过 |

### Interpretive Nodes/

| 文件 | 判定 | 处置 |
|---|---|---|
| AsideTests | 跳过 | 解释型包装节点专有 |

### Parsing/

| 文件 | 判定 | 处置 |
|---|---|---|
| BacktickTests | 全(3) | code span/未闭合反引号 + SourceSpan(dump 改写) |
| BlockDirectiveParserTests | 跳过 | 专有语法体系 |
| CommonMarkConverterTests | 全(1) | 跨行链接解析不崩溃 + 位置有效 |
| DoxygenCommandParserTests | 跳过 | 专有节点族 |
| SourceURLTests | 跳过 | 节点携带 source URL 无对应;smart 标点未实现 |

### Performance/

| 文件 | 判定 | 处置 |
|---|---|---|
| EditPerformanceTests | 跳过 | 性能基准(已确认不移植) |
| MarkupChildrenPerformanceTests | 跳过 | 性能基准 |

### Structural Restrictions/

| 文件 | 判定 | 处置 |
|---|---|---|
| BasicBlockContainerTests | 部分 | 编辑序列语义 → 编辑 API 组合重写;类型安全维度跳过 |
| BasicInlineContainerTests | 部分 | 同上 |
| ListItemContainerTests | 部分 | 同上;listItems ↔ 过滤 ListItem 迭代 |

### Utility/

| 文件 | 判定 | 处置 |
|---|---|---|
| AssertElementDidntChange | 跳过 | 测试辅助,依赖 hasSameStructure + ID |

### Visitors/

| 文件 | 判定 | 处置 |
|---|---|---|
| MarkupFormatterTests | 部分(~40/84) | 核心节点打印 → MarkdownRenderer 断言(期望按实际输出调整);SimpleRoundTrip 23 个改为"输出→重解析→结构相等";Options/LineSplitting/Table/Doxygen/BlockDirective/SymbolLink/InlineAttributes/README 跳过 |
| MarkupRewriterTests | 部分(2) | 空改写恒等/删除 Strong/大写 Text → Visitor+编辑 API;修正原文件 `funcTestDeleteEveryOccurrence` 命名错误(永不被 XCTest 发现);/tmp 写文件逻辑不移植 |
| MarkupTreeDumperTests | 跳过 | 专有输出格式 |
| MarkupVisitorTests | 跳过 | 泛型 Result visitor 机制无对应 |
| MarkupWalkerTests | 全(2) | defaultVisit 全树计数 + 逐类型分发 → AbstractVisitor;共享 fixture Everything.md;CustomInline → CustomNode |
