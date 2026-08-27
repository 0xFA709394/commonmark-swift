#if canImport(UIKit)
import CoreText
import Foundation

#if canImport(UIKit)
  import UIKit
#elseif canImport(AppKit)
  import AppKit
#endif

import os

/// Thread-safe tag-name → `TextAttachment` subclass registry.
///
/// Uses `OSAllocatedUnfairLock` to protect a `[String: AnyClass]` dictionary
/// that is lazily bootstrapped with the four built-in attachment subclasses on
/// first access.
private enum TextAttachmentRegistry {
  private static let storage = OSAllocatedUnfairLock<[String: AnyClass]>(
    initialState: [
      "img": ImageTextAttachment.self,
      "video": VideoTextAttachment.self,
      "iframe": IframeTextAttachment.self,
      "object": ObjectTextAttachment.self,
    ])

  static func register(_ cls: AnyClass, forTagName tagName: String) {
    storage.withLock { lookup in
      if let previous = lookup[tagName], previous !== cls {
        NSLog(
          "Replacing previously registered class '%@' for tag name '%@' with '%@'",
          NSStringFromClass(previous), tagName, NSStringFromClass(cls))
      }
      lookup[tagName] = cls
    }
  }

  static func classForTagName(_ tagName: String) -> AnyClass? {
    storage.withLock { $0[tagName] }
  }
}

/// An object to represent an attachment in an HTML/rich text view.
@objc(CMKTextAttachment)
class TextAttachment: NSTextAttachment {

  @objc var displaySize: CGSize = .zero

  // MARK: - TextKit 桥接

  /// TextKit(UITextView 等)经 attachmentBounds 布局附件;桥接 CMKCoreText 的 displaySize。
  /// 原版由 CMKAttributedTextContentView 自绘布局,不读 NSTextAttachment 尺寸,故无需同步。
  override func attachmentBounds(
    for textContainer: NSTextContainer?, proposedLineFragment lineFrag: CGRect,
    glyphPosition position: CGPoint, characterIndex charIndex: Int
  ) -> CGRect {
    if displaySize.width > 0, displaySize.height > 0 {
      return CGRect(origin: .zero, size: displaySize)
    }
    return super.attachmentBounds(
      for: textContainer, proposedLineFragment: lineFrag, glyphPosition: position,
      characterIndex: charIndex)
  }
  @objc var originalSize: CGSize {
    get { return _originalSize }
    set {
      if !newValue.equalTo(_originalSize) {
        _originalSize = newValue
        if displaySize.width == 0 || displaySize.height == 0 {
          setDisplaySize(newValue, withMaxDisplaySize: _maxImageSize)
        }
      }
    }
  }
  var _originalSize: CGSize = .zero
  var _maxImageSize: CGSize = .zero

  @objc var contentURL: URL?
  @objc var hyperLinkURL: URL?
  @objc var hyperLinkGUID: String?

  @objc var attributes: [String: String]?

  @objc var verticalAlignment: TextAttachmentVerticalAlignment = .baseline

  private var _fontLeading: CGFloat = 0
  private var _fontAscent: CGFloat = 0
  private var _fontDescent: CGFloat = 0

  // MARK: - Creating Text Attachments

  /// Factory method that returns the appropriate subclass for the given element's tag name.
  class func textAttachment(with element: HTMLElement, options: [String: Any]?)
    -> TextAttachment?
  {
    guard let cls = TextAttachmentRegistry.classForTagName(element.name) else {
      return nil
    }

    guard let attachmentClass = cls as? TextAttachment.Type else {
      return nil
    }

    let attachment = attachmentClass.init()
    return attachment.configured(with: element, options: options)
  }

  /// The designated initializer for members of the TextAttachment class cluster.
  func configured(with element: HTMLElement, options: [String: Any]?) -> Self {
    _originalSize = element.size

    _maxImageSize = .zero
    if let maxImageSizeValue = options?[CMKMaxImageSize] as? NSValue {
      #if canImport(UIKit)
        _maxImageSize = maxImageSizeValue.cgSizeValue
      #else
        _maxImageSize = maxImageSizeValue.sizeValue
      #endif
    }

    setDisplaySize(_originalSize, withMaxDisplaySize: _maxImageSize)

    attributes = element.attributes
    return self
  }

  // MARK: - NSCoding

  // 子类一旦重写 init(coder:) 必须重新声明;否则安全归档(pasteboard 拷贝等)直接抛异常。
  override class var supportsSecureCoding: Bool { true }

  override func encode(with coder: NSCoder) {
    super.encode(with: coder)
    coder.encode(displaySize, forKey: "displaySize")
    coder.encode(_originalSize, forKey: "originalSize")
    coder.encode(_maxImageSize, forKey: "maxImageSize")
    coder.encode(contentURL, forKey: "contentURL")
    coder.encode(attributes as NSDictionary?, forKey: "attributes")
    // 显式按 Int 编码:UInt 会经 Any 桥接成 NSNumber,安全解码 decodeInt64 会拒绝
    coder.encode(Int(verticalAlignment.rawValue), forKey: "verticalAlignment")
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    displaySize = coder.decodeCGSize(forKey: "displaySize")
    _originalSize = coder.decodeCGSize(forKey: "originalSize")
    _maxImageSize = coder.decodeCGSize(forKey: "maxImageSize")
    // 安全编码下必须用 decodeObject(of:);裸 decodeObject 会因类不在白名单而失败
    contentURL = coder.decodeObject(of: NSURL.self, forKey: "contentURL") as URL?
    attributes =
      coder.decodeObject(of: [NSDictionary.self, NSString.self], forKey: "attributes")
      as? [String: String]
    verticalAlignment =
      TextAttachmentVerticalAlignment(
        rawValue: UInt(coder.decodeInteger(forKey: "verticalAlignment"))) ?? .baseline
  }

  override init(data contentData: Data?, ofType uti: String?) {
    super.init(data: contentData, ofType: uti)
  }

  // MARK: - Vertical Alignment

  /// Inspects the given font and records the font's ascent, descent and leading.
  @objc func adjustVerticalAlignment(for font: CTFont) {
    _fontLeading = CTFontGetLeading(font)
    _fontAscent = CTFontGetAscent(font)
    _fontDescent = CTFontGetDescent(font)
  }

  /// The ascent to use during layout
  @objc func ascentForLayout() -> CGFloat {
    switch verticalAlignment {
    case .baseline:
      return displaySize.height
    case .top:
      return _fontAscent
    case .center:
      let halfHeight = (_fontAscent + _fontDescent) / 2.0
      return halfHeight - _fontDescent + displaySize.height / 2.0
    case .bottom:
      return displaySize.height - _fontDescent
    }
  }

  /// The descent to use during layout
  @objc func descentForLayout() -> CGFloat {
    switch verticalAlignment {
    case .baseline:
      return 0
    case .top:
      return displaySize.height - _fontAscent
    case .center:
      let halfHeight = (_fontAscent + _fontDescent) / 2.0
      return halfHeight - _fontAscent + displaySize.height / 2.0
    case .bottom:
      return _fontDescent
    }
  }

  // MARK: - Display Size

  /// Updates the display size optionally passing a maximum size that it should not exceed.
  @objc func setDisplaySize(_ displaySize: CGSize, withMaxDisplaySize maxDisplaySize: CGSize)
  {
    var size = displaySize

    if _originalSize.width != 0 && _originalSize.height != 0 {
      if size.width == 0 && size.height == 0 {
        size = _originalSize
      } else if size.width == 0 && size.height != 0 {
        let factor = _originalSize.height / size.height
        size.width = round(_originalSize.width / factor)
      } else if size.width != 0 && size.height == 0 {
        let factor = _originalSize.width / size.width
        size.height = round(_originalSize.height / factor)
      }
    }

    if maxDisplaySize.width > 0 && maxDisplaySize.height > 0 {
      if maxDisplaySize.width < size.width || maxDisplaySize.height < size.height {
        let scale = min(maxDisplaySize.width / size.width, maxDisplaySize.height / size.height)
        size = CGSize(width: round(size.width * scale), height: round(size.height * scale))
      }
    }

    self.displaySize = size
  }

  // MARK: - Subclass Customization

  /// Registers a class for use when encountering a specific tag name.
  ///
  /// Thread-safe. Re-registering the same class for a tag is a silent no-op; the
  /// "Replacing previously registered class" log only fires when the new class is
  /// actually different from the existing registration.
  @objc class func registerClass(_ theClass: AnyClass, forTagName tagName: String) {
    TextAttachmentRegistry.register(theClass, forTagName: tagName)
  }

  /// The class to use for a tag name. Thread-safe.
  @objc class func registeredClass(forTagName tagName: String) -> AnyClass? {
    return TextAttachmentRegistry.classForTagName(tagName)
  }
}

#if !canImport(UIKit)
  // On macOS, NSCoder doesn't have encodeCGSize/decodeCGSize by default, but
  // the ObjC code uses NSCoder+CMKCompatibility which adds them for Mac.
  // Since we import CMKCoreText which includes that category, they should be available.
#endif

#endif
