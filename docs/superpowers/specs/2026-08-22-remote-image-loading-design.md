# HTML 远程图片异步加载设计

**日期:** 2026-08-22
**状态:** 已确认(用户批准)
**关联:** HTML 渲染优化 #2(依赖 #1 附件占位可视化提供的加载前占位)

## 背景

HTML `<img src="https://...">` 远程图片当前只显示占位图(#1),不加载。`ImageTextAttachment.image` 仅处理 `contentURL.isFileURL`(本地)。原版 DTCoreText 经 `DTLazyImageView` 异步加载远程图片。

已有基础:
- `ImageTextAttachment`:`imageCache`、`contentURL`、`image` setter 触发 `_updateSizes(from:)`(按 HTML width/height 属性 / 宽高比 / `maxImageSize` 正确更新 `displaySize`);`attachmentBounds` 已桥接 `displaySize`(#渲染修复)。
- `MarkdownImageLoader` 协议 + `URLSessionImageLoader`(URLSession + NSCache 内存缓存 + 并发合并,主线程回调)已存在,markdown 路径在用。
- `EmbeddedViewManager.syncAttachmentSizes` 的局部重排模式:`edited + invalidateGlyphs + invalidateLayout`。

## 目标

HTML 路径(整文档 `MarkdownView.html` 与 markdown 内嵌 HTML)的远程 `<img>` 异步加载:先显示占位图(#1),加载完成后换真图并局部重排;失败保留占位图。

## 已确认的关键决策

| 决策点 | 结论 |
|---|---|
| 加载方式 | 附件自加载 + host 重排。**不**引入 markdown 的 `EmbeddedViewManager` 覆盖视图机制(HTML 附件由 TextKit 直接绘制,保持两路径独立、低侵入)。 |
| 接入点 | 统一在 `MarkdownView` 层:`renderHtml()` 与 `renderMarkdown()` 设置 attributedText 后,枚举远程 `ImageTextAttachment` 调 `imageLoader` 加载。覆盖 markdown 内嵌 HTML 与整文档 HTML。 |
| 尺寸更新 | 设 `attachment.image` → 既有 `_updateSizes(from:)` 更新 `displaySize`,`attachmentBounds` 桥接自动生效,无需额外尺寸逻辑。 |
| 重排 | 复用 `edited(.editedAttributes) + invalidateGlyphs(forCharacterRange:) + invalidateLayout(forCharacterRange:)`,仅作用该附件 range。 |
| 缓存 | 复用 `URLSessionImageLoader` 的 NSCache + 并发合并。re-render(宽度变化)新建附件实例 → 从缓存立即返回,无重复网络请求。 |
| 失败 | 加载失败保留占位图(不 crash、不空白、不重试)。 |
| 并发安全 | `weak` 持有 textView/attachment;回调前校验 range 仍在 textStorage 长度内(re-render 后旧 range 可能失效)。 |

## 架构

```
MarkdownView.renderHtml() / renderMarkdown()
  → attributedText 设置后
  → HTMLRemoteImageLoader.loadRemoteImages(in: textView, loader: imageLoader)
      枚举 textStorage 中 ImageTextAttachment 且 contentURL 非 fileURL
      → 每个: loader.loadImage(url) { image in
            image != nil:
              attachment.image = image        // _updateSizes 更新 displaySize
              校验 range 有效 → edited + invalidateGlyphs + invalidateLayout
            image == nil:
              保留占位图(#1),不动
        }
```

## 改动清单

1. **新建** `Sources/CommonMarkUI/html/HTMLRemoteImageLoader.swift`:
   - `enum HTMLRemoteImageLoader { static func loadRemoteImages(in textView: UITextView, loader: any MarkdownImageLoader) }`
2. **修改** `Sources/CommonMarkUI/MarkdownView.swift`:
   - `renderHtml()`:`attributedText = final` 后调用 `HTMLRemoteImageLoader.loadRemoteImages(in: self, loader: imageLoader)`。
   - `renderMarkdown()`:`embeddedViewManager.install(...)` 后调用同一 helper(markdown 内嵌 HTML 的远程图附件)。
3. **测试** `Tests/CommonMarkUITests/HTMLRemoteImageLoaderTests.swift`(`@testable import CommonMarkUI`,iOS 模拟器):
   - 桩 `StubImageLoader: MarkdownImageLoader`(主线程同步返回 2×2 测试图)。
   - `testRemoteImageLoadsAndSwapsPlaceholder`:渲染 `<img width=80 height=60 src="https://...">` → 初始为占位 → loadRemoteImages 后附件 `image` 为真图(非占位)、`displaySize` 按属性保持 80×60。
   - `testLocalFileImageNotReloaded`:`<img src="local.png">`(fileURL)不触发 loader(loader 调用计数为 0)。
   - `testFailedLoadKeepsPlaceholder`:桩返回 nil → 附件 `image` 仍为占位(非 nil)、尺寸不变。
   - `testMarkdownEmbeddedHtmlImageLoads`:markdown 文本含 `<img src="https://...">` → 同样加载替换。
   - 回归:既有 92 库测试 + 18 demo 测试全绿。

## 测试

TDD,iOS 模拟器:
- 远程图加载后 image 非占位、尺寸正确。
- 本地图不触发 loader。
- 失败保留占位。
- markdown 内嵌 HTML 同样生效。

## 风险与对策

1. **re-render 陈旧 range**:回调时文本可能已 re-render(宽度变化)。用 `weak` + 校验 `range.upperBound <= textStorage.length`;附件被替换则 `weak att` 为 nil,直接丢弃。
2. **重复重排**:每次 re-render 新建附件 → 从缓存立即返回 → 设 image + 局部重排。正确且轻量(无网络)。无需"已加载"标记。
3. **placeholder 与真图尺寸跳变**:有 width/height 属性时尺寸稳定;无属性时从占位(64×64 或 originalSize)变为真图宽高比自适应 — 是预期行为(图片加载后按真实尺寸)。
4. **主线程回调**:`URLSessionImageLoader` 已保证;`ImageTextAttachment._updateSizes` 与 TextKit 重排均在主线程。

## 非目标

- 磁盘缓存、加载进度指示、失败重试 UI
- markdown 原生图片路径(走 `EmbeddedViewManager` 覆盖视图,不动)
- video/iframe/object 的真实内容加载(占位 + 外链即可)
- macOS
