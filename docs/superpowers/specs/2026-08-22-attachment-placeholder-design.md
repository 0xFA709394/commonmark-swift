# HTML 附件占位可视化设计

**日期:** 2026-08-22
**状态:** 已确认(用户批准)
**关联:** HTML 渲染优化 #1(共 4 项;后续:#2 远程图片异步加载、#3 链接交互/高亮、#4 渲染性能)

## 背景

内化 CMKCoreText(DTCoreText)后,`VideoTextAttachment`/`IframeTextAttachment`/`ObjectTextAttachment` 在 UITextView 下表现为空白框:`attachmentBounds`(已桥接 `displaySize`)正确留出尺寸,但 `image` 为 nil,TextKit 无内容绘制。原版 DTCoreText demo 经 `CMKAttributedTextContentView` 委托(`CMKTextAttachmentDrawing`)绘制占位图标(播放按钮等);本库 UITextView 路径不走该委托。

对照分析 dump 显示:原版 `DTVideoTextAttachment size=320x240`、`DTIframeTextAttachment size=360x270` 均可见;本库对应附件 `size=0x0`(已修尺寸,但内容仍空)。

## 目标

为 video/iframe/object 附件生成可见占位图(覆盖 `displaySize` 区域),使占位框可识别、可点击打开 `contentURL`。并为 #2 远程图片异步加载铺垫加载前占位态。

## 已确认的关键决策

| 决策点 | 结论 |
|---|---|
| 占位图生成 | 运行时按 `displaySize` 用 Core Graphics 绘制 `UIImage`:圆角浅灰底 + 居中 SF Symbol 图标 + 可选尺寸标注。各子类区分图标。惰性生成并缓存到实例。 |
| 接入点 | 各子类重写 `image` getter,与现有 `ImageTextAttachment.image` override 路径一致;TextKit 经 `attachmentBounds`(已桥接)用 `image` 填充。 |
| 点击打开外链 | 渲染时把 `contentURL` 写入该附件 run 的 `.link` attribute(若 run 无 `.link`),复用现有 `onLinkTap`/`linkDelegate`,不引入新委托。 |
| 远程图片加载前占位 | `ImageTextAttachment.image` 在远程 URL 且未加载时返回加载前占位(浅灰底 + 破图图标)。本期不接 loader,仅占位;#2 接入 `MarkdownImageLoader` 后替换为加载结果。 |
| 字体/颜色 | SF Symbol 图标 + `MarkdownStyle.secondaryTextColor` 系色调;无硬编码魔数。 |
| 平台 | 维持 `#if canImport(UIKit)`(html/ 全部已包裹);`UIImage` 绘制仅 iOS。 |

## 架构

```
┌─ TextAttachmentPlaceholder.swift(新)───────────────────┐
│  enum AttachmentPlaceholder {                            │
│    static func image(size: CGSize, icon: String,         │
│                      tint: UIColor, label: String?)      │
│         -> UIImage?                                      │
│    // Core Graphics:圆角矩形 + 居中 SF Symbol + 右下角  │
│    // 尺寸/类型标注;像素对齐 UIScreenScale              │
│  }                                                       │
└──────────────────────────────────────────────────────────┘
        ▲                          ▲                      ▲
        │ override image           │ override image       │ override image(远程未加载分支)
   VideoTextAttachment      IframeTextAttachment     ImageTextAttachment
   ObjectTextAttachment ────┘
```

- 占位图随 `displaySize` 变化;`displaySize` 为 0 时回退 `originalSize`,仍为 0 时用默认 64×64。
- 缓存:实例 `lazy var _placeholderImage: UIImage?` 或在 getter 内 memoize;`displaySize` 变更不重建(尺寸已由 layout 锁定,渲染后不变)。

## 改动清单

1. **新建** `Sources/CommonMarkUI/html/TextAttachmentPlaceholder.swift`:
   - `enum AttachmentPlaceholder` + `static func image(size:icon:tint:label:) -> UIImage?`
   - 图标常量:`video = "play.fill"`、`iframe = "link"`、`object = "square.dashed"`(SF Symbol,iOS 13+ 自带)、`imageBroken = "photo"`。
2. **修改** `VideoTextAttachment.swift` / `IframeTextAttachment.swift` / `ObjectTextAttachment.swift`:
   - 重写 `image` getter:返回 `AttachmentPlaceholder.image(size: displaySize, icon: <对应>, tint: <style.secondaryTextColor>, label: nil)`;缓存。
3. **修改** `ImageTextAttachment.swift`:
   - `image` getter 远程 URL 且 `_image == nil` 且 `contentURL?.isFileURL == false` 分支:返回加载前占位(`icon: "photo"`,label: nil)。
4. **修改** `AttributedStringRenderer.swift` HTML 路径(`renderInlineContentAsHtml`/`visit(_ htmlBlock:)` 产物后处理)与 `MarkdownView.renderHtml`:
   - 遍历产物,对带 `NSAttachmentAttributeName` 且附件 `contentURL != nil` 且 run 无 `.link` 的位置追加 `.link = contentURL`。
   - 提取为内部 helper(共享)。
5. **测试** `Tests/CommonMarkUITests/AttachmentPlaceholderTests.swift`(iOS 模拟器,`@testable import CommonMarkUI`):
   - `testVideoAttachmentHasPlaceholderImage`:`<video src="...">` → 附件 `image != nil`、`attachmentBounds().size == displaySize`。
   - `testIframeAttachmentHasPlaceholderImage`:同上。
   - `testObjectAttachmentHasPlaceholderImage`:同上。
   - `testAttachmentContentURLBecomesLinkAttribute`:渲染产物中附件 run 含 `.link == contentURL`。
   - `testRemoteImageShowsPlaceholderBeforeLoad`:`<img src="https://...">` → `image` 非空(占位)。
   - 回归:既有 83 库测试 + 18 demo 测试全绿。

## 测试

TDD,iOS 模拟器(`xcodebuild -only-testing:CommonMarkUITests/AttachmentPlaceholderTests`):
- 占位图非 nil 且尺寸正确。
- `contentURL` → `.link` attribute 接通。
- 远程图片加载前占位非 nil。
- 回归:既有 83 库测试 + 18 demo 测试全绿。

## 风险与对策

1. **SF Symbol 可用性**:iOS 13+ 自带;部署目标已对齐 iOS 16。`UIImage(systemName:)` 失败回退纯文字标签("▶"/"链接"等)。
2. **占位图缓存内存**:每附件实例缓存一张;大文档(WarAndPeace 无附件)无影响。附件数有限,可接受。
3. **`.link` 追加副作用**:附件 run 同时有文本 `.link`?不会——附件 run 仅含 `\u{fffc}` 字符,无既有 `.link`。安全。
4. **`displaySize` 为 0**:`ObjectTextAttachment` 可能无 width/height 属性 → 用 `originalSize`,仍 0 → 默认 64×64,不崩溃。
5. **#2 衔接**:`ImageTextAttachment` 占位分支加 `// TODO(#2): 异步加载后替换` 注释,后续接入 loader 时仅改此分支。

## 非目标

- 真实视频播放 / iframe 网页渲染(占位 + 外链即可)
- 远程图片实际网络加载(#2)
- 自定义占位视图委托(沿用 `NSTextAttachment.image`)
- macOS 支持
