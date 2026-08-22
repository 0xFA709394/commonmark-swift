# HTML 链接交互/高亮设计

**日期:** 2026-08-22
**状态:** 已确认(用户批准)
**关联:** HTML 渲染优化 #3

## 背景

HTML 链接的**颜色、下划线、点击**已正常(`linkColor` 经 `linkTextAttributes`、CSS 下划线、`onLinkTap`/`linkDelegate`)。原版 DTCoreText 在触摸链接时闪高亮色(经 `DTLinkButton`/`DTAttributedTextContentView` 触摸追踪 + `a:active` CSS);本库 UITextView 路径只有默认变暗,自定义高亮色未生效。

已有基础:
- builder 管线已支持 `CMKDefaultLinkHighlightColor` option → 注入 `a:active {color:}` 进全局样式表(`BuilderState.swift:139-148`)→ `AnchorHTMLElement.highlightedTextColor` → 存 `CMKLinkHighlightColorAttribute`("CMKLinkHighlightColor")到链接 run。
- `MarkdownStyle` 有 `linkColor`(.systemBlue),无 `linkHighlightColor`。

## 目标

HTML 链接触摸时显示自定义高亮色(对齐 DTCoreText demo 的触摸红闪),抬起恢复。基础交互(颜色/下划线/点击)保持不变。

## 已确认的关键决策

| 决策点 | 结论 |
|---|---|
| 高亮色来源 | `MarkdownStyle` 新增 `linkHighlightColor`(UIColor,默认 `linkColor.withAlphaComponent(0.6)`);htmlOptions 传 `CMKDefaultLinkHighlightColor` 走既有管线存 attribute。 |
| 触摸切换机制 | `MarkdownView` 加 `UILongPressGestureRecognizer`(`minimumPressDuration ≈ 0`、`cancelsTouchesInView = false`、允许与内置链接点击共存)。began 命中链接 range → 换前景色;ended/cancelled/failed → 恢复。 |
| 生效范围 | `.link` run 有 `CMKLinkHighlightColorAttribute` 时用其值;否则回退 `style.linkHighlightColor`(顺带覆盖 markdown 原生链接,统一 UX)。只改 `foregroundColor`,不触发布局重排。 |
| 冲突规避 | 与 UITextView 内置链接点击共存(can't cancel touches;手势不改变布局,仅重绘)。 |

## 架构

```
MarkdownStyle.linkHighlightColor(新,默认 linkColor 调暗)
  → htmlOptions[CMKDefaultLinkHighlightColor]
  → builder:a:active → CMKLinkHighlightColorAttribute 存链接 run

MarkdownView 新增 UILongPressGestureRecognizer(minDuration≈0):
  began: point → layoutManager.characterIndex → 该 index 的 .link run
         → 取高亮色(CMKLinkHighlightColorAttribute ?? style.linkHighlightColor)
         → 记录原 foregroundColor + range,临时换高亮色
  ended/cancelled/failed: 恢复原色
```

## 改动清单

1. `Sources/CommonMarkUI/MarkdownStyle.swift`:新增 `@objc public var linkHighlightColor: UIColor`(默认 `linkColor.withAlphaComponent(0.6)`;注意在 `linkColor` 之后初始化)。
2. `Sources/CommonMarkUI/MarkdownView.swift` + `Sources/CommonMarkUI/AttributedStringRenderer.swift` 的 htmlOptions:传 `CMKDefaultLinkHighlightColor: style.linkHighlightColor`。
3. `Sources/CommonMarkUI/MarkdownView.swift`:
   - `commonInit()` 加 `UILongPressGestureRecognizer`(`minimumPressDuration = 0.01`、`cancelsTouchesInView = false`)。
   - 手势处理:`began` 命中 `.link` range 换高亮色;`ended/cancelled/failed` 恢复。
   - 私有 helper:`linkRange(at point:) -> (NSRange, UIColor)?`。
4. 测试 `Tests/CommonMarkUITests/HTMLLinkHighlightTests.swift`(`@testable import`):
   - 渲染 `<a href>` 链接 HTML → 链接 run 含 `CMKLinkHighlightColorAttribute`。
   - 命中链接 point 调用手势 began 逻辑 → 该 range `foregroundColor` 变为高亮色。
   - 手势 ended → 恢复 `linkColor`。
   - 非链接位置 → 无变化。
   - 回归:既有库 + demo 测试全绿。

## 测试

TDD,iOS 模拟器:
- 链接 run 带高亮 attribute。
- 触摸 began 换色、ended 恢复。
- 非链接区域不响应。

## 风险与对策

1. **与内置链接点击冲突**:`cancelsTouchesInView = false` + 手势不改布局。触摸抬起时手势恢复颜色,UITextView 正常触发 `onLinkTap`。
2. **颜色恢复时机**:中断(cancelled/failed)也恢复;`touchesCancelled` 由手势 failed 覆盖。
3. **markdown 原生链接**:无 `CMKLinkHighlightColorAttribute`,回退 `style.linkHighlightColor`,UX 统一。
4. **重复手势触发**:began 已高亮则忽略;维护 `_highlightedLinkRange` 状态。

## 非目标

- 长按链接预览、链接按钮化(DTLinkButton 式覆盖视图)、自定义链接装饰
- markdown 原生链接的颜色/下划线改动(仅触摸高亮统一)
- macOS
