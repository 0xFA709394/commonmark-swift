# 附件占位可视化实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 按 `docs/superpowers/specs/2026-08-22-attachment-placeholder-design.md` 为 video/iframe/object 附件生成可见占位图并接通 `contentURL` 点击,使 UITextView 路径下附件不再空白。

**Architecture:** 新增 `TextAttachmentPlaceholder.swift`(Core Graphics 占位图渲染器);`VideoTextAttachment`/`IframeTextAttachment`/`ObjectTextAttachment`/`ImageTextAttachment` 各重写 `image` getter 返回占位图;HTML 渲染产物经一个共享 helper 注入 `.link = contentURL` 到附件 run。

**Tech Stack:** Swift 5.9、UIKit/Core Graphics、SF Symbols(iOS 13+,部署目标 iOS 16)、XCTest(iOS 模拟器 `iPhone 17 Pro`)。

## 仓库关键事实(执行时不要重新探索)

- 附件类位于 `Sources/CommonMarkUI/html/`,均为 `class XxxTextAttachment: TextAttachment`(内部,`#if canImport(UIKit)` 包裹);基类 `TextAttachment` 有 `displaySize`/`contentURL`/`_originalSize`/`verticalAlignment`,`attachmentBounds` 已桥接 `displaySize`(`TextAttachment.swift:51-62`)。
- `ImageTextAttachment.image` getter(`ImageTextAttachment.swift:424-447`):`_image == nil` 时,`contentURL` 为本地文件则 `UIImage(contentsOfFile:)` 并缓存;远程 URL 当前 `cachedImage == nil` 返回 nil。
- `MarkdownStyle`(`Sources/CommonMarkUI/MarkdownStyle.swift`):`secondaryTextColor`(UIColor,.secondaryLabel)、`textColor`、`linkColor`、`bodyFont`。
- HTML 产物入口两处:`AttributedStringRenderer.appendBuilderOutput(_:)`(`AttributedStringRenderer.swift:128-134`,markdown 内嵌 HTML 行内路径)与 `MarkdownView.renderHtml()`(`MarkdownView.swift:181`,`attributedText = rendered`,整文档 HTML 路径)。
- 测试 target `CommonMarkUITests` 已用 `@testable import CommonMarkUI`(见 `MarkdownViewEmbeddedTests.swift`),可访问内部类型。现有 `MarkdownViewHtmlTests.swift` 用 `import CommonMarkUI`(公开 API);新测试文件用 `@testable`。
- 测试运行命令:`xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/<Class> 2>&1 | grep -E "error:|Executed|failed" | tail -4`
- 提交:`git -c user.name="opencode" -c user.email="opencode@local" commit -m "..."`

---

### Task 1: 占位图渲染器(TDD)

**Files:**
- Create: `Sources/CommonMarkUI/html/TextAttachmentPlaceholder.swift`
- Test: `Tests/CommonMarkUITests/AttachmentPlaceholderTests.swift`

- [ ] **Step 1: 写失败测试** — 新建 `Tests/CommonMarkUITests/AttachmentPlaceholderTests.swift`:

```swift
#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class AttachmentPlaceholderTests: XCTestCase {

    func testPlaceholderImageNonNilForKnownIcons() {
        for icon in ["play.fill", "link", "square.dashed", "photo"] {
            let img = AttachmentPlaceholder.image(
                size: CGSize(width: 100, height: 100), icon: icon,
                tint: .secondaryLabel, label: nil)
            XCTAssertNotNil(img, "nil placeholder for icon \(icon)")
            XCTAssertEqual(img?.size, CGSize(width: 100, height: 100))
        }
    }

    func testPlaceholderFallsBackWhenSFSymbolMissing() {
        // 不存在的 SF Symbol 名:不应崩溃,回退为纯底色图(仍非 nil)
        let img = AttachmentPlaceholder.image(
            size: CGSize(width: 64, height: 48), icon: "this.does.not.exist",
            tint: .secondaryLabel, label: nil)
        XCTAssertNotNil(img)
    }

    func testPlaceholderZeroSizeUsesDefault() {
        let img = AttachmentPlaceholder.image(
            size: .zero, icon: "play.fill", tint: .secondaryLabel, label: nil)
        XCTAssertNotNil(img)
        XCTAssertGreaterThan(img!.size.width, 0)
    }
}
#endif
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/AttachmentPlaceholderTests 2>&1 | grep -E "error:|Executed|failed" | tail -4`
Expected: 编译失败(`AttachmentPlaceholder` 未定义)。

- [ ] **Step 3: 实现渲染器** — 新建 `Sources/CommonMarkUI/html/TextAttachmentPlaceholder.swift`:

```swift
#if canImport(UIKit)
import UIKit

/// 按运行时尺寸绘制附件占位图:圆角浅灰底 + 居中 SF Symbol + 可选右下角标注。
/// UITextView 路径下 video/iframe/object 附件无原生绘制,用此占位使其可见。
enum AttachmentPlaceholder {

    static let defaultSize = CGSize(width: 64, height: 64)

    static func image(
        size: CGSize, icon: String, tint: UIColor, label: String?
    ) -> UIImage? {
        let drawSize: CGSize
        if size.width > 0, size.height > 0 {
            drawSize = size
        } else {
            drawSize = defaultSize
        }

        let scale = UIScreen.main.scale
        let renderer = UIGraphicsImageRenderer(size: drawSize, scale: scale)
        return renderer.image { ctx in
            let rect = CGRect(origin: .zero, size: drawSize)
            // 圆角浅灰底
            let bg = UIColor.systemGray6
            bg.setFill()
            UIBezierPath(roundedRect: rect, cornerRadius: 6).fill()

            // 细边框
            tint.withAlphaComponent(0.3).setFill()
            let border = UIBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 6)
            border.lineWidth = 1
            border.stroke()

            // 居中 SF Symbol 图标(约 40% 短边),失败则回退纯文字标签
            let iconLength = min(drawSize.width, drawSize.height) * 0.4
            if let symbol = UIImage(systemName: icon)?
                .applyingSymbolConfiguration(.init(pointSize: iconLength, weight: .regular))?
                .withTintColor(tint, renderingMode: .alwaysOriginal)
            {
                let iconRect = CGRect(
                    x: drawSize.width / 2 - symbol.size.width / 2,
                    y: drawSize.height / 2 - symbol.size.height / 2,
                    width: symbol.size.width,
                    height: symbol.size.height)
                symbol.draw(in: iconRect)
            } else if let fallback = fallbackGlyph(for: icon) {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: iconLength, weight: .regular),
                    .foregroundColor: tint,
                ]
                let str = NSAttributedString(string: fallback, attributes: attrs)
                let textRect = str.boundingRect(
                    with: drawSize, options: [.usesLineFragmentOrigin, .centerdTextAlignment],
                    context: nil)
                str.draw(with: textRect, options: [.usesLineFragmentOrigin], context: nil)
            }

            // 可选右下角标注
            if let label, !label.isEmpty {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 10),
                    .foregroundColor: tint.withAlphaComponent(0.8),
                ]
                let str = NSAttributedString(string: label, attributes: attrs)
                let textSize = str.size()
                let labelRect = CGRect(
                    x: drawSize.width - textSize.width - 4,
                    y: drawSize.height - textSize.height - 2,
                    width: textSize.width + 4,
                    height: textSize.height + 2)
                str.draw(with: labelRect, options: [.usesLineFragmentOrigin], context: nil)
            }
            _ = ctx
        }
    }

    private static func fallbackGlyph(for icon: String) -> String? {
        switch icon {
        case "play.fill": return "▶"
        case "link": return "⛓"
        case "square.dashed": return "▢"
        case "photo": return ""nil
        default: return nil
        }
    }
}
#endif
```

注意:`NSAttributedString.Key.centerdTextAlignment` 在 iOS 中不存在;上面用了 `.centerdTextAlignment` 仅为说明意图,实际实现应删去该选项(不传对齐 options,用手动计算 rect 居中)。Step 3 实际提交时把 `options: [.usesLineFragmentOrigin, .centerdTextAlignment]` 改为 `options: [.usesLineFragmentOrigin]`。

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/AttachmentPlaceholderTests 2>&1 | grep -E "error:|Executed|failed" | tail -4`
Expected: `Executed 3 tests, with 0 failures`。若有编译错误(如上面的 `.centerdTextAlignment`),按 Step 3 注释修正后再跑。

- [ ] **Step 5: 提交**

```bash
git add Sources/CommonMarkUI/html/TextAttachmentPlaceholder.swift Tests/CommonMarkUITests/AttachmentPlaceholderTests.swift
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): add attachment placeholder renderer"
```

---

### Task 2: video/iframe/object 附件占位图接入(TDD)

**Files:**
- Modify: `Sources/CommonMarkUI/html/VideoTextAttachment.swift`
- Modify: `Sources/CommonMarkUI/html/IframeTextAttachment.swift`
- Modify: `Sources/CommonMarkUI/html/ObjectTextAttachment.swift`
- Modify: `Tests/CommonMarkUITests/AttachmentPlaceholderTests.swift`(追加测试)

- [ ] **Step 1: 写失败测试** — 在 `AttachmentPlaceholderTests.swift` 末尾(`#endif` 之前)追加:

```swift
    // MARK: - 子类占位图

    private func attachment(in html: String, at index: Int = 0) -> NSTextAttachment? {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.html = html
        var found: NSTextAttachment?
        view.attributedText.enumerateAttribute(
            .attachment, in: NSRange(location: 0, length: view.attributedText.length)
        ) { value, _, stop in
            if let att = value as? NSTextAttachment {
                found = att
                stop.pointee = true
            }
        }
        return found
    }

    func testVideoAttachmentHasPlaceholderImage() {
        let att = attachment(in: #"<video width="320" height="240" src="https://example.com/v.mp4"></video>"#)
        XCTAssertNotNil(att)
        XCTAssertNotNil(att?.image, "video attachment has no placeholder image")
        let bounds = att?.attachmentBounds(
            for: nil, proposedLineFragment: .zero, glyphPosition: .zero, characterIndex: 0) ?? .zero
        XCTAssertEqual(bounds.size, CGSize(width: 320, height: 240))
    }

    func testIframeAttachmentHasPlaceholderImage() {
        let att = attachment(in: #"<iframe width="640" height="360" src="https://youtube.com/embed/x"></iframe>"#)
        XCTAssertNotNil(att)
        XCTAssertNotNil(att?.image, "iframe attachment has no placeholder image")
    }

    func testObjectAttachmentHasPlaceholderImage() {
        let att = attachment(in: #"<object width="100" height="50" src="https://example.com/o.swf"></object>"#)
        XCTAssertNotNil(att)
        XCTAssertNotNil(att?.image, "object attachment has no placeholder image")
    }
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/AttachmentPlaceholderTests 2>&1 | grep -E "error:|Executed .* failure" | tail -4`
Expected: 3 个新测试失败(附件 `image == nil`)。

- [ ] **Step 3: 实现 video 占位**

`VideoTextAttachment.swift` 在 `class VideoTextAttachment` 内(`configured(with:options:)` 之后、`stringByEncodingAsHTML()` 之前)插入:

```swift
  private var _placeholderImage: UIImage?

  override var image: UIImage? {
    get {
      if let img = _placeholderImage { return img }
      let tint = UIColor.secondaryLabel
      let img = AttachmentPlaceholder.image(
        size: displaySize.isEmpty ? _originalSize : displaySize,
        icon: "play.fill", tint: tint, label: "VIDEO")
      _placeholderImage = img
      return img
    }
    set { super.image = newValue }
  }
```

- [ ] **Step 4: 实现 iframe 占位**

`IframeTextAttachment.swift` 同位置插入同样结构,`icon: "link"`,`label: "IFRAME"`:

```swift
  private var _placeholderImage: UIImage?

  override var image: UIImage? {
    get {
      if let img = _placeholderImage { return img }
      let img = AttachmentPlaceholder.image(
        size: displaySize.isEmpty ? _originalSize : displaySize,
        icon: "link", tint: UIColor.secondaryLabel, label: "IFRAME")
      _placeholderImage = img
      return img
    }
    set { super.image = newValue }
  }
```

- [ ] **Step 5: 实现 object 占位**

`ObjectTextAttachment.swift` 同位置插入,`icon: "square.dashed"`,`label: "OBJECT"`:

```swift
  private var _placeholderImage: UIImage?

  override var image: UIImage? {
    get {
      if let img = _placeholderImage { return img }
      let img = AttachmentPlaceholder.image(
        size: displaySize.isEmpty ? _originalSize : displaySize,
        icon: "square.dashed", tint: UIColor.secondaryLabel, label: "OBJECT")
      _placeholderImage = img
      return img
    }
    set { super.image = newValue }
  }
```

- [ ] **Step 6: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/AttachmentPlaceholderTests 2>&1 | grep -E "Executed|failed" | tail -3`
Expected: `Executed 6 tests, with 0 failures`。

- [ ] **Step 7: 提交**

```bash
git add Sources/CommonMarkUI/html/VideoTextAttachment.swift Sources/CommonMarkUI/html/IframeTextAttachment.swift Sources/CommonMarkUI/html/ObjectTextAttachment.swift Tests/CommonMarkUITests/AttachmentPlaceholderTests.swift
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): render placeholder images for video/iframe/object attachments"
```

---

### Task 3: 远程图片加载前占位(TDD)

**Files:**
- Modify: `Sources/CommonMarkUI/html/ImageTextAttachment.swift`(image getter 远程分支)
- Modify: `Tests/CommonMarkUITests/AttachmentPlaceholderTests.swift`(追加测试)

- [ ] **Step 1: 写失败测试** — `AttachmentPlaceholderTests.swift` 追加:

```swift
    func testRemoteImageShowsPlaceholderBeforeLoad() {
        let att = attachment(in: #"<img width="80" height="60" src="https://example.com/remote.png">"#)
        XCTAssertNotNil(att)
        // 远程图片本期不加载,但应有占位图(非 nil),尺寸跟随 displaySize
        XCTAssertNotNil(att?.image, "remote image has no placeholder before load")
    }
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/AttachmentPlaceholderTests/testRemoteImageShowsPlaceholderBeforeLoad 2>&1 | grep -E "Executed|failed" | tail -3`
Expected: 1 测试失败(远程 `image == nil`)。

- [ ] **Step 3: 实现** — `ImageTextAttachment.swift` 的 `image` getter(`@objc override var image: UIImage?` 的 get 块),在 `return cachedImage`(远程 `cachedImage == nil` 时返回 nil 的位置)改为返回占位。把:

```swift
          return cachedImage
        }
      }
      return _image
```

改为:

```swift
          if cachedImage == nil, !contentURL.isFileURL {
            // 远程图:本期不接 loader,返回加载前占位(#2 接入后替换)
            let size = displaySize.isEmpty ? _originalSize : displaySize
            return AttachmentPlaceholder.image(
              size: size, icon: "photo", tint: .secondaryLabel, label: nil)
          }
          return cachedImage
        }
      }
      return _image
```

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/AttachmentPlaceholderTests 2>&1 | grep -E "Executed|failed" | tail -3`
Expected: `Executed 7 tests, with 0 failures`。

- [ ] **Step 5: 提交**

```bash
git add Sources/CommonMarkUI/html/ImageTextAttachment.swift Tests/CommonMarkUITests/AttachmentPlaceholderTests.swift
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): show placeholder for remote images before async load"
```

---

### Task 4: contentURL → .link 注入(TDD)

**Files:**
- Create: `Sources/CommonMarkUI/html/HTMLAttachmentLinkInjector.swift`(共享 helper)
- Modify: `Sources/CommonMarkUI/AttributedStringRenderer.swift`(`appendBuilderOutput`)
- Modify: `Sources/CommonMarkUI/MarkdownView.swift`(`renderHtml`)
- Modify: `Tests/CommonMarkUITests/AttachmentPlaceholderTests.swift`(追加测试)

- [ ] **Step 1: 写失败测试** — `AttachmentPlaceholderTests.swift` 追加:

```swift
    func testAttachmentContentURLBecomesLinkAttribute() {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.html = #"<video width="320" height="240" src="https://example.com/v.mp4"></video>"#
        let s = view.attributedText
        var foundLink: URL?
        s.enumerateAttribute(.link, in: NSRange(location: 0, length: s.length)) { value, _, _ in
            if let url = value as? URL { foundLink = url }
        }
        XCTAssertEqual(foundLink?.absoluteString, "https://example.com/v.mp4")
    }

    func testExistingLinkOnRunNotOverwritten() {
        // 行内 HTML <a> 包裹的附件:run 已有 .link,不应被 contentURL 覆盖
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.html = #"<a href="https://anchor.example.com"><img width="40" height="40" src="https://example.com/i.png"></a>"#
        let s = view.attributedText
        var links = [URL]()
        s.enumerateAttribute(.link, in: NSRange(location: 0, length: s.length)) { value, _, _ in
            if let url = value as? URL { links.append(url) }
        }
        // 期望保留 anchor 链接(image 的 contentURL 不覆盖)
        XCTAssertTrue(links.contains(URL(string: "https://anchor.example.com")!))
    }
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/AttachmentPlaceholderTests 2>&1 | grep -E "Executed|failed" | tail -3`
Expected: 2 个新测试失败(无 `.link` 注入)。

- [ ] **Step 3: 实现 helper** — 新建 `Sources/CommonMarkUI/html/HTMLAttachmentLinkInjector.swift`:

```swift
#if canImport(UIKit)
import UIKit

/// 把带 contentURL 的附件 run 注入 .link(若该 run 无 .link),复用现有 onLinkTap/linkDelegate。
/// UITextView 路径下附件不跑 CMKTextAttachmentDrawing 委托,靠 .link attribute 接通点击。
enum HTMLAttachmentLinkInjector {

    static func inject(into string: NSAttributedString) -> NSAttributedString {
        let result = NSMutableAttributedString(attributedString: string)
        let full = NSRange(location: 0, length: result.length)
        result.enumerateAttribute(.attachment, in: full, options: []) { value, range, _ in
            guard let attachment = value as? TextAttachment,
                let url = attachment.contentURL ?? attachment.hyperLinkURL
            else { return }
            // 仅在该 run 尚无 .link 时注入,避免覆盖 <a> 已有链接
            let existing = result.attribute(.link, at: range.location, effectiveRange: nil)
            if existing == nil {
                result.addAttribute(.link, value: url, range: range)
            }
        }
        return result
    }
}
#endif
```

- [ ] **Step 4: 接入 AttributedStringRenderer**

`AttributedStringRenderer.swift` 的 `appendBuilderOutput(_:)` 改为在裁尾后、append 前注入:

把:

```swift
    private func appendBuilderOutput(_ rendered: NSAttributedString) {
        let content = NSMutableAttributedString(attributedString: rendered)
        while content.length > 0, content.string.hasSuffix("\n") {
            content.deleteCharacters(in: NSRange(location: content.length - 1, length: 1))
        }
        output.append(content)
    }
```

改为:

```swift
    private func appendBuilderOutput(_ rendered: NSAttributedString) {
        let content = NSMutableAttributedString(attributedString: rendered)
        while content.length > 0, content.string.hasSuffix("\n") {
            content.deleteCharacters(in: NSRange(location: content.length - 1, length: 1))
        }
        HTMLAttachmentLinkInjector.inject(into: content)
        output.append(content)
    }
```

注意:`inject(into:)` 返回新 NSAttributedString;上面直接传 `content`(NSMutableAttributedString)— 把签名改为 `static func inject(into string: NSMutableAttributedString)` 原地修改更省。最终采用原地版:

```swift
    static func inject(into string: NSMutableAttributedString) {
        let full = NSRange(location: 0, length: string.length)
        string.enumerateAttribute(.attachment, in: full, options: []) { value, range, _ in
            guard let attachment = value as? TextAttachment,
                let url = attachment.contentURL ?? attachment.hyperLinkURL
            else { return }
            let existing = string.attribute(.link, at: range.location, effectiveRange: nil)
            if existing == nil {
                string.addAttribute(.link, value: url, range: range)
            }
        }
    }
```

`appendBuilderOutput` 调用改为 `HTMLAttachmentLinkInjector.inject(into: content)`(一行,无返回值)。

- [ ] **Step 5: 接入 MarkdownView.renderHtml**

`MarkdownView.swift` 的 `renderHtml()` 中 `attributedText = rendered` 改为:

```swift
        let final = NSMutableAttributedString(attributedString: rendered)
        HTMLAttachmentLinkInjector.inject(into: final)
        attributedText = final
```

- [ ] **Step 6: 跑测试确认通过**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:CommonMarkUITests/AttachmentPlaceholderTests 2>&1 | grep -E "Executed|failed" | tail -3`
Expected: `Executed 9 tests, with 0 failures`。

- [ ] **Step 7: 提交**

```bash
git add Sources/CommonMarkUI/html/HTMLAttachmentLinkInjector.swift Sources/CommonMarkUI/AttributedStringRenderer.swift Sources/CommonMarkUI/MarkdownView.swift Tests/CommonMarkUITests/AttachmentPlaceholderTests.swift
git -c user.name="opencode" -c user.email="opencode@local" commit -m "feat(ui): inject contentURL as link attribute on attachment runs"
```

---

### Task 5: 全量回归

- [ ] **Step 1: macOS 回归**

Run: `swift test 2>&1 | grep -cE "error:|failed"`
Expected: `0`

- [ ] **Step 2: iOS 库回归**

Run: `xcodebuild test -project CommonMark.xcodeproj -scheme CommonMark-All -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | grep -E "Executed|TEST (SUCCEEDED|FAILED)" | tail -3`
Expected: `Executed 92 tests, with 0 failures`(83 + 9 新),`TEST SUCCEEDED`。

- [ ] **Step 3: demo 回归(含 27 snippet 扫描)**

Run: `xcodebuild test -workspace MarkdownUIDemo/MarkdownUIDemo.xcworkspace -scheme MarkdownUIDemo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | grep -E "Executed|TEST (SUCCEEDED|FAILED)" | tail -3`
Expected: `Executed 18 tests, with 0 failures`,`TEST SUCCEEDED`。

- [ ] **Step 4: 视觉核对(可选)**

```bash
APP=$(find ~/Library/Developer/Xcode/DerivedData/MarkdownUIDemo-*/Build/Products/Debug-iphonesimulator -name "MarkdownUIDemo.app" -maxdepth 1 | head -1)
xcrun simctl install booted "$APP" && xcrun simctl launch booted com.commonmarkswift.MarkdownUIDemo
```
打开 "CMKCoreText HTML 示例" → Video/Objects/SUBVIEWS snippet:附件应显示占位图(图标 + 标签)而非空白;点击应触发 `onLinkTap`(默认打开外链)。

---

## Self-Review 记录(计划作者已完成)

- **Spec 覆盖**:占位图渲染器→Task 1;video/iframe/object 占位→Task 2;远程图片加载前占位→Task 3;`.link` 注入→Task 4;测试五点(占位非 nil、尺寸、远程占位、link 注入、不覆盖既有 link)分别落于 Task 1-4;全量回归→Task 5。非目标(真实播放/网页、远程加载、自定义委托、macOS)均未纳入。
- **Placeholder 扫描**:Task 1 Step 3 中 `.centerdTextAlignment` 标注为需修正项并给出修正说明(非占位,是具体可执行指令);其余步骤均含完整代码/命令。
- **类型一致性**:`AttachmentPlaceholder.image(size:icon:tint:label:)` 签名在 Task 1-3 一致;`HTMLAttachmentLinkInjector.inject(into: NSMutableAttributedString)` 在 Task 4 Step 3-5 一致;`TextAttachment.contentURL`/`hyperLinkURL`(既有)用法一致;`displaySize`/`_originalSize`(既有)访问一致。
