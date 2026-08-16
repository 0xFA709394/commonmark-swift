# MarkdownView(iOS UIKit 组件)+ Demo 设计

**日期:** 2026-08-14
**状态:** 已确认(用户口头批准)

## 目标

基于本仓库(commonmark-java 的 Swift 移植)提供:

1. 库内新组件 `MarkdownView`:UIKit 控件,传入 markdown 字符串即可统一解析并原生渲染显示,Swift 与 Objective-C 均可调用。
2. 一个 iOS demo app:展示各语法元素的渲染效果,并含 OC 调用示例。

## 已确认的关键决策

| 决策点 | 结论 |
|---|---|
| 渲染方案 | NSAttributedString + UITextView(原生 TextKit,不用 WKWebView) |
| 组件归属 | MarkdownView 作为库的一部分:新 SPM target `CommonMarkUI` |
| 语法范围 | 核心 CommonMark + 全部已移植扩展(Strikethrough/Ins/HeadingAnchor/TaskListItems/ImageAttributes/Autolink/YAMLFrontMatter/GFMTables/GFMAlerts/Footnotes) |
| Demo 形态 | 示例列表 + 详情页;另含 OC 示例页 |
| 组件结构 | `MarkdownView` 直接继承 `UITextView`(方案 A),非 UIView 组合 |
| 平台 | iOS 16+(与 Package.swift 一致);macOS 下整个 target 用 `#if canImport(UIKit)` 条件编译为空,保证 SPM 全平台可构建 |

## 架构

```
┌─────────────────────────────────────────────┐
│ CommonMarkUI (新 SPM target, iOS 16+)        │
│                                             │
│  MarkdownView : UITextView (@objc)          │
│    ├─ markdown: String   // set 时触发渲染   │
│    ├─ style: MarkdownStyle                  │
│    └─ onLinkTap: ((URL) -> Bool)?           │
│                                             │
│  MarkdownStyle : NSObject (@objc)           │
│    字体阶梯/颜色/间距/代码背景/引用条等      │
│                                             │
│  AttributedStringRenderer : AbstractVisitor │
│    AST → NSMutableAttributedString(样式栈)  │
└──────────────┬──────────────────────────────┘
               │ depends on
┌──────────────▼──────────────────────────────┐
│ CommonMark + 10 个扩展 target                │
│ Parser(启用全部扩展) → AST                  │
└─────────────────────────────────────────────┘

Demo/MarkdownDemo (Xcode app, SPM local 引用仓库根)
  ExampleListViewController (Swift, UITableView)
  ExampleDetailViewController (Swift, 全屏 MarkdownView)
  ObjcExampleViewController (Objective-C + bridging header)
  Examples.swift (示例 markdown 常量)
```

## 组件设计

### MarkdownView

```swift
@objc public final class MarkdownView: UITextView {
    /// 设置/读取 markdown 原文;设置时同步解析并渲染
    @objc public var markdown: String { get set }
    /// 渲染样式(OC 可用对象)
    @objc public var style: MarkdownStyle { get set }
    /// 链接点击拦截;返回 false 走默认行为(Swift-only,OC 用 delegate)
    public var onLinkTap: ((URL) -> Bool)?
    @objc public weak var linkDelegate: MarkdownViewLinkDelegate? // OC 等价回调
}
```

- 初始化:`isEditable = false`,`isScrollEnabled = true`,`textContainerInset`、`linkTextAttributes` 按 style 配置。
- `markdown` setter:Parser(全部扩展)→ `AttributedStringRenderer.render(document)` → `attributedText`。
- 解析/渲染在主线程同步执行(demo 与典型场景文本量小,不引入异步复杂度)。
- OC 调用形态:`[[MarkdownView alloc] initWithFrame:r]` → `view.markdown = @"# Hi"`。

### MarkdownStyle

`@objc` 成员均为 UIKit 值类型(UIFont/UIColor/CGFloat),OC 可直接读写:

- `bodyFont`(默认 `.preferredFont(forTextStyle: .body)`)
- `headingFonts: [UIFont]`(H1–H6 阶梯,默认 UIFontMetrics 放大的 title 系列)
- `textColor` / `secondaryTextColor` / `linkColor`
- `codeFont`(等宽)、`codeBackgroundColor`、`codeBlockCornerRadius`
- `quoteBarColor`、`quoteIndent`
- `paragraphSpacing`、`lineSpacing`
- `tableBorderColor`、`checkboxCheckedImage`/`checkboxUncheckedImage`(nil 时用 ☐/☑ 字符)
- `class var defaultStyle: MarkdownStyle`(避免与 OC 的 `default` 关键字冲突,不以 `default` 命名)

`style` 的 setter 会用新样式对当前 `markdown` 重新渲染;`markdown` 与 `style` 的写入都是同步完成。

### AttributedStringRenderer(内部)

`AbstractVisitor` 子类,与库内 Html/Text 渲染器同风格:

- **样式栈**:进入 Strong/Emphasis/Strikethrough/Ins 等节点时 push 属性,离开时 pop,保证嵌套(粗体内斜体)正确叠加;字重/倾斜通过 UIFontDescriptor symbolicTraits 合成。
- **块级间距**:每个块结尾补 `\n` + paragraphSpacing,paragraphStyle 用 NSMutableParagraphStyle。
- **标题**:按 level 取 headingFonts;HeadingAnchor 扩展的 id 不影响渲染。
- **列表**:缩进栈;BulletList 前缀 `•`,OrderedList 前缀递增序号;ListItem 内块间不额外空行。
- **TaskListItems**:checked → ☑ / checkboxCheckedImage(NSTextAttachment),否则 ☐。
- **代码**:行内 code 用 codeFont+codeBackgroundColor(attribute);FencedCodeBlock/IndentedCodeBlock 整段等宽字体+背景色段落(圆角视觉以背景色属性近似,不做自定义 drawing)。
- **引用**:段落左侧缩进 + 用 `NSAttributedString.Key` 段落样式模拟;引用条视觉用 paragraphStyle 的 headIndent + 前缀 "▍" 着色(近似实现,避免 TextKit 自定义布局复杂度)。
- **链接/Autolink**:`.link` attribute = URL;颜色由 linkTextAttributes 控制。
- **图片(Image/ImageAttributes)**:显示占位附件 `NSTextAttachment`(问号方框)后接 alt 文本;不做网络加载(demo 规模,YAGNI)。
- **表格(GFMTables)**:等宽字体文本表;按列宽计算填充空格,对齐方式(LEFT/CENTER/RIGHT)影响填充方向;header 行加粗,分隔行用 `─`。
- **GFMAlerts**:alert 类型(NOTE/TIP/IMPORTANT/WARNING/CAUTION)→ 前缀标签行着色(蓝/绿/紫/橙/红),内容按引用块样式渲染。
- **Footnotes**:引用渲染为上标 `[^n]`;定义区在文末渲染为小字列表。
- **YAMLFrontMatter**:front matter 块不渲染正文(与 Html 渲染一致)。
- **Strikethrough**:`.strikethroughStyle`;**Ins**:`.underlineStyle`。
- **HtmlInline/HtmlBlock**:按纯文本原样显示(与 TextContentRenderer 行为接近)。

### Demo app

- 位置:`Demo/MarkdownDemo/`(手写 `.xcodeproj`,不与根目录 `CommonMark.xcodeproj` 冲突;`etc/generate-xcodeproj.py` 只管库工程,demo 工程独立维护)。
- 引用:Xcode "Add Local Package" 指向仓库根,链接 `CommonMarkUI` 产物。
- 页面:
  1. `ExampleListViewController`:UITableView,单元格为示例名(标题/强调/列表/代码/表格/任务清单/脚注/Alerts/删除线+Ins/图片+链接/混合长文/OC 调用示例)。
  2. `ExampleDetailViewController`:全屏 MarkdownView,`markdown` 设为对应示例文本。
  3. `ObjcExampleViewController.m`:纯 OC 代码创建 MarkdownView、设置 style、markdown;经 bridging header 引用 Swift 类。
- `Examples.swift`:静态常量数组 `[(title: String, markdown: String)]`。

### 测试

`Tests/CommonMarkUITests/`(SPM testTarget,iOS 16;CI 上用 iPhone 模拟器跑):

- 标题字体阶梯正确(H1 字号 > 正文)
- Strong/Emphasis/嵌套 trait 断言(`.traitBold`/`.traitItalic`)
- Link attribute 值正确
- 表格列对齐填充字符数正确
- TaskList 勾选字符 ☑/☐
- 段落间距 attribute 存在且等于 style.paragraphSpacing

UI 展示效果由 demo 人工验证,不写 UI 自动化测试(YAGNI)。

## 工程改动清单

1. `Package.swift`:新增 `CommonMarkUI` library + target(依赖 CommonMark 及 10 个扩展 target)+ `CommonMarkUITests` testTarget。
2. `Sources/CommonMarkUI/`:`MarkdownView.swift`、`MarkdownStyle.swift`、`AttributedStringRenderer.swift`。
3. `Tests/CommonMarkUITests/`。
4. `Demo/MarkdownDemo/`:Xcode app 工程 + 上述 4 个源码文件 + bridging header。
5. `etc/generate-xcodeproj.py`:TARGETS 增加 CommonMarkUI(framework, iOS-only 说明)与 CommonMarkUITests;重新生成 `CommonMark.xcodeproj`。

## 错误处理

- markdown 为非法/空字符串:渲染为空文本,不抛错(Parser 本身容错)。
- 链接 URL 非法:不添加 `.link` attribute,按普通文本显示。

## 非目标(本期不做)

- 图片网络下载/缓存
- MarkdownView 编辑能力(只读展示)
- macOS/AppKit 版本的 MarkdownView
- 表格的真实边框线绘制(TextKit 自定义 layout)
- UI 自动化测试
