# MarkdownView 表格/图片内嵌自定义视图设计

**日期:** 2026-08-16
**状态:** 已确认(用户逐节批准)

## 目标

将 `MarkdownView`(CommonMarkUI)中 markdown 表格(GFMTables)与图片节点的渲染方式,从纯文本/小图标占位改为**在 UITextView 中嵌入原生自定义视图**:

- 表格:由等宽 ASCII 文本表 → 原生网格视图(边框、表头加粗底色、列对齐、单元格富文本与可点链接、超宽横向滚动)。
- 图片:由 `photo` 图标 + alt 文本 → 原生图片视图(内置异步加载 + 可插拔加载器、尺寸规则、占位/失败重试、点击回调)。
- 接入方可通过工厂钩子整体替换表格/图片视图实现。

## 已确认的关键决策

| 决策点 | 结论 |
|---|---|
| 嵌入机制 | TextKit 1 附件占位 + 手动子视图定位(方案 A);不用 TextKit 2 `NSTextAttachmentViewProvider`,不改为多视图拼接 |
| 图片来源 | 内置 URLSession 异步加载(内存缓存)+ 可插拔 `MarkdownImageLoader` 协议 |
| 视图定制 | 内置默认视图 + 工厂钩子(Swift 闭包 / OC delegate 协议) |
| 表格能力 | 完整网格:边框、表头加粗+底色、列对齐、单元格行内样式、链接可点、超宽横向滚动 |
| 图片尺寸 | `{width= height=}` 属性 > 宽高比自适应文本宽 > 占位高度;`maxImageHeight` 封顶 |
| 交互 | 图片点击走新增 `onImageTap`/OC delegate;表格内链接复用现有 `onLinkTap`/`linkDelegate`;失败占位点击重试 |
| 嵌入视图层级 | 始终块级(独占一行),即使图片写在段落中间 |
| 平台 | 与现有 CommonMarkUI 一致:iOS 16+;`#if canImport(UIKit)` 条件编译 |

## 架构

```
Sources/CommonMarkUI/
├── MarkdownView.swift              (改造:接线 + 公开 API)
├── AttributedStringRenderer.swift  (改造:表格/图片 → 附件占位 + 内容模型)
├── EmbeddedContent.swift           (新增:内容模型 + EmbeddedTextAttachment)
├── EmbeddedViewManager.swift       (新增:附件↔视图映射、几何定位、尺寸回填)
├── MarkdownTableView.swift         (新增:内置表格网格视图)
├── MarkdownImageView.swift         (新增:内置图片视图)
└── ImageLoader.swift               (新增:加载器协议 + URLSession 默认实现)
```

### 渲染流程

1. `MarkdownView.renderMarkdown()` 解析 AST 后调用渲染器;渲染器返回值从 `NSAttributedString` 改为 `RenderResult`:
   ```swift
   struct RenderResult {
       let string: NSAttributedString
       let embeddedContents: [EmbeddedContent]  // 按文档顺序
   }
   ```
   原 `render(_:) -> NSAttributedString` 保留为便捷包装,现有测试不破坏。
2. 渲染器遇到 `TableBlock` / `Image` 节点:
   - 提取内容模型(表格:表头/对齐/行,单元格为富文本;图片:URL、alt、`{width= height=}` 属性)
   - 创建 `EmbeddedTextAttachment`(NSTextAttachment 子类,带 `contentID`),初始 `bounds` 按尺寸规则计算,插入 `\u{FFFC}` 占位符(独占一行,块级处理,前后补换行)
   - 将 `(attachment, content)` 追加进结果列表
3. `MarkdownView` 拿到结果:`attributedText = string` → 通知 `EmbeddedViewManager`:
   - 移除全部旧嵌入视图 → 为每个 content 经工厂(接入方自定义优先,否则内置)创建视图 → 加为 UITextView 子视图(随滚动自然移动)
4. **几何定位:** `layoutSubviews()` 与 textContainer 尺寸变化时,对每个 attachment 用 `layoutManager.boundingRect(forGlyphRange:)` 求位置,设置对应视图 frame(扣除 `textContainerInset`)。
5. **图片异步回填:** 图片加载成功后按真实宽高比更新该 attachment 的 `bounds` → `textStorage` 局部重排 → 重新定位所有视图(只改高度,宽度不变)。

### 关键取舍

- 嵌入视图始终块级(独占一行)——简化布局与定位,视觉符合预期。
- 重渲染(重设 `markdown`/`style`)时全量重建嵌入视图,不做增量复用(视图数量少,简单可靠)。
- 附件↔视图通过 `contentID` 关联,不依赖字符位置(位置随重排变化)。

## 组件设计

### EmbeddedContent(内部 + 公开模型)

```swift
/// 渲染期产生的嵌入内容(内部)。
struct EmbeddedContent {
    enum Kind {
        case table(MarkdownTableModel)
        case image(MarkdownImageModel)
    }
    let id: UUID
    let kind: Kind
    weak var attachment: EmbeddedTextAttachment?
}

/// NSTextAttachment 子类,携带 contentID;不设置 image,仅作占位。
final class EmbeddedTextAttachment: NSTextAttachment {
    let contentID: UUID
}
```

```swift
@objc public final class MarkdownTableModel: NSObject {
    @objc public let header: [NSAttributedString]      // 表头单元格(富文本)
    @objc public let alignments: [NSNumber]            // NSTextAlignment.rawValue 包装(枚举数组 OC 不可表示);.natural 表示未指定
    @objc public let rows: [[NSAttributedString]]      // 数据行
    // Swift 便利:init(header:alignmentValues:rows:) 与 var alignmentValues: [NSTextAlignment]
}

@objc public final class MarkdownImageModel: NSObject {
    @objc public let url: URL?          // destination 解析结果;非法 URL 为 nil
    @objc public let altText: String
    @objc public let width: NSNumber?   // ImageAttributes {width=} 指定值(CGFloat? OC 不可表示)
    @objc public let height: NSNumber?  // ImageAttributes {height=} 指定值
}
```

- 表格单元格富文本:渲染器对 `TableCell` 子节点(粗体/行内代码/链接等)递归用自身渲染,保留行内样式与 `.link` 属性(替代现有 `plainText` 纯文本)。
- `TableCell.Alignment` → `NSTextAlignment` 映射:left→`.left`,center→`.center`,right→`.right`,nil→`.natural`。

### MarkdownTableView(内置表格视图)

```
MarkdownTableView (UIView)
└── UIScrollView (纵向滚动禁用,仅内容超宽时横向滚动)
    └── TableGridContentView
        ├── 每个单元格一个 UILabel(numberOfLines = 0,attributedText)
        ├── 边框:细 UIView 拼网格线,颜色 style.tableBorderColor
        └── 表头行:字体加粗 + style.tableHeaderBackgroundColor 底色
```

**尺寸算法(两遍,抽取为静态可测方法):**

1. **量宽:** 每列理想宽度 = 该列所有单元格 `boundingRect(with: 无限宽)` 最大值(含 cellPadding)。总宽 ≤ 容器宽 → 等比拉伸至容器宽;超宽 → 各列压缩到「理想宽与最小宽(最长单词宽)之间」后仍超宽,则保持压缩结果并开启横向滚动。
2. **量高:** 列宽确定后逐行取该行单元格在列宽下最大高度,累加得总高。
3. 视图 `intrinsicContentSize` = (容器宽, 总高);管理器据此设置 attachment `bounds`。

**交互:** 单元格 UILabel 开启 `isUserInteractionEnabled`,UITapGestureRecognizer 命中字符 → 取 `.link` 属性 → 走 `MarkdownView.onLinkTap`/`linkDelegate`;回调返回 false/未实现时 `UIApplication.shared.open(url)`(与正文默认行为对齐)。

### MarkdownImageView(内置图片视图)

```
MarkdownImageView (UIView,圆角 imageCornerRadius,裁剪)
├── UIImageView (contentMode = .scaleAspectFit)
├── 占位层:style.imagePlaceholderColor 底色 + "photo" 图标(加载前/加载中)
└── 失败层:图标 + alt 文本 + "点击重试"(UITapGestureRecognizer)
```

**尺寸规则(管理器在布局时执行):**

```
宽度 = min(width属性 ?? 容器宽, 容器宽)
高度:
  1. width、height 属性都给定 → 直接用给定 height
  2. 仅给 height → 用给定 height(宽度按上行规则,即容器宽)
  3. 仅给 width → 未加载时用占位高度;加载成功后按该 width 与真实宽高比等比换算
  4. 属性均未给:已加载成功 → 宽度 / 图片真实宽高比;未加载 → style.imagePlaceholderHeight(默认 120)
  全部受 style.maxImageHeight(默认 400)封顶
```

加载成功 → 回调管理器 → 更新 attachment `bounds` → 局部重排 + 重新定位。

**交互:** 点击图片 → `onImageTap`/OC delegate 回传 `(url, altText)`;未设置回调则不响应。失败占位点击 → 重新加载(不触发 onImageTap)。

### ImageLoader

```swift
@objc public protocol MarkdownImageLoader {
    /// 加载图片;completion 总在主线程回调。
    @objc func loadImage(for url: URL, completion: @escaping @MainActor (UIImage?) -> Void)
}
```

默认实现 `URLSessionImageLoader`(单例 `.shared`):`URLSession` 数据任务 + `NSCache` 内存缓存,同一 URL 并发请求合并为一个任务。不含磁盘缓存(YAGNI);接入方可替换为 Kingfisher/SDWebImage 包装。

### EmbeddedViewManager(内部)

- 持有 `[(EmbeddedContent, UIView)]` 映射。
- `install(contents:in:markdownView:)`:全量重建(移除旧视图、经工厂创建新视图、addSubview)。
- `layoutViews()`:遍历映射,`layoutManager.boundingRect(forGlyphRange:)` 定位;由 `MarkdownView.layoutSubviews()` 与 textContainer 尺寸变化驱动。
- 处理 `EmbeddedViewSizing` 回调:视图高度确定/变化 → 同步 attachment `bounds` → 重排重定位。

### 自定义视图约定(文档注释)

- 视图 frame 由 MarkdownView 管理:宽度 = 文本容器宽,高度来自视图 `sizeThatFits`/`intrinsicContentSize`。
- 高度确定后需经内部协议 `EmbeddedViewSizing`(`var onSizeChange: ((CGSize) -> Void)?`)回调同步 attachment 尺寸;内置与自定义视图均可遵守。
- 自定义图片视图内部加载图片时应使用 `MarkdownView.imageLoader`,保证缓存复用。

## 公开 API 汇总(MarkdownView 新增)

```swift
/// 图片加载器;默认 URLSessionImageLoader.shared。
@objc public var imageLoader: any MarkdownImageLoader

/// 嵌入视图工厂/图片点击的 OC 代理。
@objc public weak var embeddedDelegate: (any MarkdownViewEmbeddedDelegate)?

/// 返回自定义表格视图;返回 nil 使用内置 MarkdownTableView。(仅 Swift)
public var tableViewProvider: ((MarkdownTableModel) -> UIView?)?

/// 返回自定义图片视图;返回 nil 使用内置 MarkdownImageView。(仅 Swift)
public var imageViewProvider: ((MarkdownImageModel) -> UIView?)?

/// 图片点击回调。(仅 Swift;OC 用 embeddedDelegate)
public var onImageTap: ((URL?, String) -> Void)?
```

```swift
@objc public protocol MarkdownViewEmbeddedDelegate: AnyObject {
    @objc optional func markdownView(_ markdownView: MarkdownView, viewForTable model: MarkdownTableModel) -> UIView?
    @objc optional func markdownView(_ markdownView: MarkdownView, viewForImage model: MarkdownImageModel) -> UIView?
    @objc optional func markdownView(_ markdownView: MarkdownView, didTapImageWithURL url: URL?, altText: String)
}
```

Swift 闭包与 OC delegate 互斥,闭包优先。

## MarkdownStyle 新增成员

| 成员 | 默认 | 说明 |
|---|---|---|
| `tableBorderColor` | `.separator` | (已有,本次从"预留"变为实际生效) |
| `tableBorderWidth` | 1/UIScreen.scale | 网格线宽 |
| `tableCellPadding` | 8 | 单元格内边距 |
| `tableHeaderBackgroundColor` | `.secondarySystemBackground` | 表头底色 |
| `imagePlaceholderColor` | `.secondarySystemBackground` | 图片占位/加载中底色 |
| `imageCornerRadius` | 6 | 图片视图圆角 |
| `imagePlaceholderHeight` | 120 | 未加载时占位高度 |
| `maxImageHeight` | 400 | 图片高度上限 |

## 测试方案(Tests/CommonMarkUITests/,沿用现有轻量风格)

1. **渲染器·表格**(`MarkdownTableEmbeddedTests.swift`):GFM 表格 → 1 个 `￼` + 1 个 `.table` 内容;表头/行数/对齐提取;单元格富文本保留行内样式(粗体 trait、`.link`);空表头不产生嵌入内容。
2. **渲染器·图片**:`![alt](url)` → 占位符 + `.image` 内容(url/alt 正确);`{width= height=}` 解析进模型;非法 destination → `url == nil`。
3. **尺寸规则**(抽取的静态纯函数):属性尺寸优先、宽高比自适应、占位高度、`maxImageHeight` 封顶各分支。
4. **表格尺寸算法**:窄表拉伸到容器宽、超宽表横向滚动标志、行高累加。
5. **图片加载器**:mock `URLProtocol` 拦截——成功返回图片、失败回调 nil、同 URL 第二次命中缓存不再发请求。
6. **管理器定位**:含表格+图片的 markdown,`layoutIfNeeded` 后断言子视图数量、frame 非零、位置与 attachment 字符矩形一致(容差 1pt)。
7. **回归**:现有全部测试保持通过(`render()` 包装保证旧断言不破;`testImageRendersAttachmentAndAltText` 等需适配:图片不再行内渲染 alt 文本,改为模型断言)。

## Demo 更新(Demo/MarkdownDemo)

- 示例 markdown 增加:含行内样式的表格、远程图片 URL(含 `{width= height=}` 示例)、`onImageTap` 演示(打日志/弹窗)。

## 备注

- podspec 无需变更(新文件均在 CommonMarkUI 内,按既有的 glob 包含)。
- 仓库当前无 AGENTS.md,无需同步更新。
