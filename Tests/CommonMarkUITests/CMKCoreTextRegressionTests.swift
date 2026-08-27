#if canImport(UIKit)
import CoreText
import UIKit
import XCTest
import CommonMark
@testable import CommonMarkUI

/// 第二轮自审查的 CMKCoreText / 渲染回归测试。
final class CMKCoreTextRegressionTests: XCTestCase {

  // MARK: - NSScanner+HTML

  /// 未闭合的 rgb( 不得崩溃:scanUpToString 扫到末尾后不能再前进索引。
  func testScanHTMLColorUnterminatedRGBDoesNotCrash() {
    let scanner = Foundation.Scanner(string: "rgb(1,2,3")
    _ = scanner.scanHTMLColor() // 修复前:str.index(after: endIndex) 陷阱
  }

  func testScanHTMLColorStillParsesValidRGB() {
    let scanner = Foundation.Scanner(string: "rgb(255,0,0)")
    let result = scanner.scanHTMLColor()
    XCTAssertNotNil(result)
  }

  /// 经由 text-shadow 路径的未闭合 rgb( 同样不得崩溃(容错:仍解析出一个阴影)。
  func testCSSShadowWithUnterminatedRGBDoesNotCrash() {
    let shadows = ("1px 1px rgb(1,2,3" as NSString).arrayOfCSSShadows(
      withCurrentTextSize: 12, currentColor: nil)
    XCTAssertEqual(shadows?.count, 1)
  }

  // MARK: - NSSecureCoding

  /// 子类重写 init(coder:) 后必须重新声明 supportsSecureCoding,且安全模式下
  /// 须用 decodeObject(of:)——否则 pasteboard/secure 归档直接失败。
  func testTextAttachmentSecureCodingRoundTrip() throws {
    let attachment = ImageTextAttachment()
    attachment.contentURL = URL(string: "https://example.com/a.png")
    attachment.displaySize = CGSize(width: 40, height: 30)
    attachment.attributes = ["alt": "x"]
    attachment.verticalAlignment = .top

    let data = try NSKeyedArchiver.archivedData(
      withRootObject: attachment, requiringSecureCoding: true)
    let restored = try NSKeyedUnarchiver.unarchivedObject(
      ofClass: ImageTextAttachment.self, from: data)

    XCTAssertEqual(restored?.contentURL, attachment.contentURL)
    XCTAssertEqual(restored?.displaySize, attachment.displaySize)
    XCTAssertEqual(restored?.attributes, attachment.attributes)
    XCTAssertEqual(restored?.verticalAlignment, attachment.verticalAlignment)
  }

  func testTextBlockSecureCodingRoundTrip() throws {
    let block = TextBlock()
    block.backgroundColor = .red
    block.padding = UIEdgeInsets(top: 1, left: 2, bottom: 3, right: 4)
    block.setBorderColor(.blue, for: .minXEdge)

    let data = try NSKeyedArchiver.archivedData(
      withRootObject: block, requiringSecureCoding: true)
    let restored = try NSKeyedUnarchiver.unarchivedObject(ofClass: TextBlock.self, from: data)

    XCTAssertEqual(restored?.backgroundColor, .red)
    XCTAssertEqual(restored?.padding, UIEdgeInsets(top: 1, left: 2, bottom: 3, right: 4))
    XCTAssertEqual(restored?.borderColor(for: .minXEdge), .blue)
  }

  func testTextTableBlockSecureCodingRoundTrip() throws {
    let table = TextTable()
    table.numberOfColumns = 2
    let cell = TextTableBlock(table: table, startingRow: 1, rowSpan: 1, startingColumn: 0, columnSpan: 2)

    let data = try NSKeyedArchiver.archivedData(
      withRootObject: cell, requiringSecureCoding: true)
    let restored = try NSKeyedUnarchiver.unarchivedObject(
      ofClasses: [TextTableBlock.self, TextTable.self], from: data) as? TextTableBlock

    XCTAssertEqual(restored?.startingRow, 1)
    XCTAssertEqual(restored?.columnSpan, 2)
    XCTAssertEqual(restored?.table.numberOfColumns, 2)
  }

  /// contentID 未显式赋值时必须稳定(否则两次读取返回不同 UUID,归档值与运行值对不上)。
  func testEmbeddedTextAttachmentContentIDIsStable() {
    let attachment = EmbeddedTextAttachment(data: nil, ofType: nil)
    XCTAssertEqual(attachment.contentID, attachment.contentID)
  }

  // MARK: - CMKColorFunctions

  /// 扩展色域(out-of-range 分量)不得触发 UInt 转换陷阱;分量应钳制到 0...1。
  func testHexStringFromUIColorClampsOutOfRangeComponents() {
    let color = UIColor(displayP3Red: 1.2, green: -0.1, blue: 0.5, alpha: 1)
    XCTAssertEqual(CMKHexStringFromUIColor(color), "ff007f")
  }

  // MARK: - CSSStylesheet

  /// 注释内的单个 /(如 URL)不得终止注释——否则下一条规则的选择器被污染、规则丢失。
  func testCSSCommentContainingSlashDoesNotCorruptNextRule() {
    let sheet = CSSStylesheet(styleBlock: "/* see https://example.com/docs */ body { color: red }")
    let rule = sheet.styles()["body"] as? [String: Any]
    XCTAssertEqual(rule?["color"] as? String, "red")
  }

  /// list-style 简写中 inside/outside 是 position,不得被当作 type 吞掉(否则 marker 消失)。
  func testListStyleShorthandInsideKeepsMarkerAndSetsPosition() {
    let list = CMKTextList(styles: ["list-style": "inside"])
    XCTAssertEqual(list.position, .inside)
    XCTAssertTrue(list.hasMarker)
  }

  func testListStyleShorthandTypeAndPosition() {
    let list = CMKTextList(styles: ["list-style": "inside square"])
    XCTAssertEqual(list.position, .inside)
    XCTAssertEqual(list.markerFormat, .square)
  }

  func testStylesheetUncompressesListStyleShorthand() {
    let sheet = CSSStylesheet(styleBlock: "li { list-style: inside square }")
    let rule = sheet.styles()["li"] as? [String: Any]
    XCTAssertEqual(rule?["list-style-position"] as? String, "inside")
    XCTAssertEqual(rule?["list-style-type"] as? String, "square")
  }

  /// 纯类选择器的 matched 记录必须带 `.` 前缀——消费方按 "." 提取类名,
  /// 此前插入裸类名导致匹配信息丢失。
  func testMergedStylesRecordsPlainClassSelectorWithDotPrefix() {
    let sheet = CSSStylesheet(styleBlock: ".foo { color: red }")
    let element = HTMLElement(name: "span", attributes: ["class": "foo"])
    let result = sheet.mergedStyles(for: element, ignoreInlineStyle: false)
    XCTAssertTrue(result.matched.contains(".foo"))
  }

  // MARK: - CoreTextParagraphStyle

  /// NS→CT 段落样式转换不得丢 tailIndent。
  func testParagraphStyleConversionPreservesTailIndent() {
    let mps = NSMutableParagraphStyle()
    mps.tailIndent = -20
    let converted = CoreTextParagraphStyle.paragraphStyle(withNSParagraphStyle: mps)
    XCTAssertEqual(converted.tailIndent, -20)
  }

  /// addTabStop 之后 tabStops 属性与拷贝都必须可见新增 tab(此前属性与内部存储分离,
  /// copy 时静默丢失)。
  func testTabStopsSurviveAddAndCopy() {
    let ps = CoreTextParagraphStyle()
    ps.addTabStop(at: 10, alignment: .left)
    ps.addTabStop(at: 30, alignment: .right)
    XCTAssertEqual(ps.tabStops?.count, 2)

    let copy = ps.copy() as! CoreTextParagraphStyle
    XCTAssertEqual(copy.tabStops?.count, 2)
  }

  // MARK: - CoreTextFontDescriptor

  /// pointSize 不应四舍五入(font-size:0.8em、small-caps 缩放等会产生小数磅值)。
  func testFontDescriptorKeepsFractionalPointSize() {
    let descriptor = CoreTextFontDescriptor()
    descriptor.pointSize = 16.5
    XCTAssertEqual(descriptor.pointSize, 16.5)
  }

  /// 归档往返必须保留 pointSize(此前只编解码 name/family/traits)。
  func testFontDescriptorCodingPreservesPointSize() throws {
    let descriptor = CoreTextFontDescriptor()
    descriptor.fontName = "Helvetica"
    descriptor.pointSize = 17.5

    let data = try NSKeyedArchiver.archivedData(
      withRootObject: descriptor, requiringSecureCoding: true)
    let restored = try NSKeyedUnarchiver.unarchivedObject(
      ofClass: CoreTextFontDescriptor.self, from: data)
    XCTAssertEqual(restored?.pointSize, 17.5)
    XCTAssertEqual(restored?.fontName, "Helvetica")
  }

  /// smallCapsFeature 不参与缓存键时,同族同号的普通/小型大写请求会互相串缓存。
  func testFontCacheKeyIncludesSmallCapsFeature() {
    let plain = CoreTextFontDescriptor()
    plain.fontFamily = "Helvetica"
    plain.pointSize = 12
    let plainFont = plain.newMatchingFont()
    XCTAssertNotNil(plainFont)

    let smallCaps = CoreTextFontDescriptor()
    smallCaps.fontFamily = "Helvetica"
    smallCaps.pointSize = 12
    smallCaps.smallCapsFeature = true
    let smallCapsFont = smallCaps.newMatchingFont()

    XCTAssertNotNil(smallCapsFont)
    XCTAssertFalse(
      (plainFont as AnyObject?) === (smallCapsFont as AnyObject?),
      "small-caps 请求不得命中普通字体的缓存")
  }

  // MARK: - NSAttributedString 查询

  /// 越界 location 不得抛 NSRangeException;返回 NSNotFound。
  func testRangeOfLinkOutOfBoundsReturnsNotFound() {
    let text = NSMutableAttributedString(
      string: "hello", attributes: [.link: URL(string: "https://example.com")!])
    XCTAssertEqual(text.rangeOfLink(at: 5, url: nil).location, NSNotFound)

    var url: NSURL?
    let range = text.rangeOfLink(at: 2, url: &url)
    XCTAssertEqual(range, NSRange(location: 0, length: 5))
    XCTAssertEqual(url as URL?, URL(string: "https://example.com"))
  }

  /// CT 键下类型错误的值不得 unsafeBitCast(未定义行为);应忽略。
  func testAttributeAccessorsTolerateWrongTypedCTValues() {
    let dict = NSDictionary(dictionary: [
      kCTParagraphStyleAttributeName as String: UIColor.red,
      kCTForegroundColorAttributeName as String: "not a color",
      kCTFontAttributeName as String: 42,
    ])
    XCTAssertNil(dict.cmk_paragraphStyle())
    XCTAssertEqual(dict.cmk_foregroundColor(), .black)
    XCTAssertNil(dict.cmk_fontDescriptor())
  }

  // MARK: - AttributedStringRenderer(Markdown 路径)

  /// 空列表项(无子块)也要为 marker 行收尾,否则 marker 与下一个块粘连在同一行。
  func testEmptyListItemMarkerGetsOwnLine() {
    let doc = Parser.builder().build().parse("- \n\nnext\n")
    let rendered = AttributedStringRenderer(style: MarkdownStyle()).render(doc)
    XCTAssertEqual(rendered.string, "• \nnext")
  }

  func testMiddleEmptyListItemKeepsLineBreaks() {
    let doc = Parser.builder().build().parse("- a\n- \n- b\n")
    let rendered = AttributedStringRenderer(style: MarkdownStyle()).render(doc)
    XCTAssertEqual(rendered.string, "• a\n• \n• b")
  }

  /// headingFonts 数量不足 6 个时按 level 取字体不得越界。
  func testHeadingFontLookupClampsToAvailableFonts() {
    let style = MarkdownStyle()
    style.headingFonts = [style.bodyFont]
    let doc = Parser.builder().build().parse("## Hi\n")
    let rendered = AttributedStringRenderer(style: style).render(doc)
    XCTAssertEqual(rendered.string, "Hi")
  }

  // MARK: - MarkdownTableView

  /// 表头对齐数组短于表头列数(如经 ObjC 传入非法 rawValue 被 compactMap 丢弃)不得崩溃。
  func testTableViewToleratesShortAlignmentArray() {
    let model = MarkdownTableModel(
      header: [NSAttributedString(string: "h1"), NSAttributedString(string: "h2")],
      alignmentValues: [.left],
      rows: [])
    let view = MarkdownTableView(model: model, style: MarkdownStyle())
    XCTAssertEqual(view.labelCountForTesting, 2)
  }

  /// 数据行列数多于表头时,布局不得越界读取列宽。
  func testTableViewLayoutToleratesExtraRowCells() {
    let model = MarkdownTableModel(
      header: [NSAttributedString(string: "h")],
      alignmentValues: [.natural],
      rows: [[NSAttributedString(string: "a"), NSAttributedString(string: "b")]])
    let view = MarkdownTableView(model: model, style: MarkdownStyle())
    _ = view.preferredHeight(forWidth: 320)
    view.bounds = CGRect(x: 0, y: 0, width: 320, height: 100)
    view.layoutSubviews() // 修复前:columnWidths[1] 越界
  }

  // MARK: - Builder 分隔换行

  /// 块间分隔换行应继承前一块的属性(原 DTCoreText 行为),否则小号字体的块
  /// 会以默认字体收尾、撑大行高。
  func testFlushSeparatorNewlineInheritsAttributes() {
    let html = "<small>a</small><div>b</div>"
    guard let builder = HTMLAttributedStringBuilder(
      html: Data(html.utf8), options: [CMKDefaultFontSize: 20.0]),
      let result = builder.generatedAttributedString()
    else {
      XCTFail("builder failed")
      return
    }
    // 末尾空白裁剪只去空格/tab,保留换行
    XCTAssertEqual(result.string, "a\nb\n")
    let fontA = result.attribute(.font, at: 0, effectiveRange: nil) as? UIFont
    let fontNewline = result.attribute(.font, at: 1, effectiveRange: nil) as? UIFont
    XCTAssertNotNil(fontA)
    XCTAssertEqual(fontNewline, fontA, "分隔换行应携带前一块的字体属性")
  }
}
#endif
