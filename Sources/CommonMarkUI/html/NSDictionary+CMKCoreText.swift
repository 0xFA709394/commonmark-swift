#if canImport(UIKit)
import CoreText
import Foundation

#if canImport(UIKit)
  import UIKit
#elseif canImport(AppKit)
  import AppKit
#endif

/// Convenience methods for editors dealing with Core Text attribute dictionaries.
extension NSDictionary {

  /// Whether the font in the receiver's attributes is bold.
  @objc(cmk_isBold)
  func cmk_isBold() -> Bool {
    return cmk_fontDescriptor()?.boldTrait ?? false
  }

  /// Whether the font in the receiver's attributes is italic.
  @objc(cmk_isItalic)
  func cmk_isItalic() -> Bool {
    return cmk_fontDescriptor()?.italicTrait ?? false
  }

  /// Whether the receiver's attributes contains underlining.
  @objc(cmk_isUnderline)
  func cmk_isUnderline() -> Bool {
    if let underlineStyle = self[kCTUnderlineStyleAttributeName as String] as? NSNumber {
      return underlineStyle.intValue != Int32(CTUnderlineStyle().rawValue)
    }

    if let underlineStyle = self[NSAttributedString.Key.underlineStyle.rawValue] as? NSNumber {
      return underlineStyle.intValue != NSUnderlineStyle().rawValue
    }

    return false
  }

  /// Whether the receiver's attributes contains strike-through.
  @objc(cmk_isStrikethrough)
  func cmk_isStrikethrough() -> Bool {
    if let strikethroughStyle = self[NSAttributedString.Key.strikethroughStyle.rawValue]
      as? NSNumber
    {
      return strikethroughStyle.boolValue
    }

    return false
  }

  /// The header level of the receiver
  @objc(cmk_headerLevel)
  func cmk_headerLevel() -> Int {
    return (self[CMKHeaderLevelAttribute as String] as? NSNumber)?.intValue ?? 0
  }

  /// Whether the receiver's attributes contain a TextAttachment
  @objc(cmk_hasAttachment)
  func cmk_hasAttachment() -> Bool {
    if self[NSAttributedString.Key.attachment.rawValue] != nil {
      return true
    }
    if self["NSAttachment"] != nil {
      return true
    }
    return false
  }

  /// Retrieves the CoreTextParagraphStyle from the receiver's attributes.
  @objc(cmk_paragraphStyle)
  func cmk_paragraphStyle() -> CoreTextParagraphStyle? {
    // Try both the raw string key and the Key type (NSDictionary bridging may produce either)
    let nsValue =
      self[NSAttributedString.Key.paragraphStyle.rawValue]
      ?? self[NSAttributedString.Key.paragraphStyle]
    if let nsParagraphStyle = nsValue as? NSParagraphStyle {
      return CoreTextParagraphStyle.paragraphStyle(withNSParagraphStyle: nsParagraphStyle)
    }

    if let ctParagraphStyle = self[kCTParagraphStyleAttributeName as String],
      CFGetTypeID(ctParagraphStyle as CFTypeRef) == CTParagraphStyleGetTypeID()
    {
      let ctPS = unsafeBitCast(ctParagraphStyle as AnyObject, to: CTParagraphStyle.self)
      return CoreTextParagraphStyle(ctParagraphStyle: ctPS)
    }

    return nil
  }

  /// Retrieves the CoreTextFontDescriptor from the receiver's attributes.
  @objc(cmk_fontDescriptor)
  func cmk_fontDescriptor() -> CoreTextFontDescriptor? {
    if let ctFont = self[kCTFontAttributeName as String],
      CFGetTypeID(ctFont as CFTypeRef) == CTFontGetTypeID()
    {
      let font = unsafeBitCast(ctFont as AnyObject, to: CTFont.self)
      return CoreTextFontDescriptor.fontDescriptor(for: font)
    }

    #if canImport(UIKit)
      if let uiFont = self[NSAttributedString.Key.font.rawValue] as? UIFont {
        let ctFont = CMKCTFontCreateWithUIFont(uiFont)
        return CoreTextFontDescriptor.fontDescriptor(for: ctFont)
      }
    #endif

    return nil
  }

  /// Retrieves the foreground color.
  @objc(cmk_foregroundColor)
  func cmk_foregroundColor() -> UIColor {
    #if canImport(UIKit)
      if let color = self[NSAttributedString.Key.foregroundColor.rawValue] as? UIColor {
        return color
      }
    #elseif canImport(AppKit)
      if let color = self[NSAttributedString.Key.foregroundColor.rawValue] as? NSColor {
        return color
      }
    #endif

    if let cgColorObj = self[kCTForegroundColorAttributeName as String],
      CFGetTypeID(cgColorObj as CFTypeRef) == CGColor.typeID
    {
      let cgColor = unsafeBitCast(cgColorObj as AnyObject, to: CGColor.self)
      #if canImport(UIKit)
        return UIColor(cgColor: cgColor)
      #else
        return UIColor(cgColor: cgColor) ?? UIColor.black
      #endif
    }

    return UIColor.black
  }

  /// Retrieves the background color.
  @objc(cmk_backgroundColor)
  func cmk_backgroundColor() -> UIColor? {
    let backgroundValue = self[NSAttributedString.Key.backgroundColor.rawValue]

    #if canImport(UIKit)
      if let color = backgroundValue as? UIColor {
        return color
      }
    #elseif canImport(AppKit)
      if let color = backgroundValue as? NSColor {
        return color
      }
    #endif

    if let cgColorObj = backgroundValue,
      CFGetTypeID(cgColorObj as CFTypeRef) == CGColor.typeID
    {
      let cgColor = unsafeBitCast(cgColorObj as AnyObject, to: CGColor.self)
      return UIColor(cgColor: cgColor)
    }

    return nil
  }

  /// The text kerning value
  @objc(cmk_kerning)
  func cmk_kerning() -> CGFloat {
    if let kerningNum = self[NSAttributedString.Key.kern.rawValue] as? NSNumber {
      return CGFloat(kerningNum.floatValue)
    }

    if let kerningNum = self[kCTKernAttributeName as String] as? NSNumber {
      return CGFloat(kerningNum.floatValue)
    }

    return 0
  }

  /// Retrieves the background stroke color.
  @objc(cmk_backgroundStrokeColor)
  func cmk_backgroundStrokeColor() -> UIColor? {
    if let cgColorObj = self[CMKBackgroundStrokeColorAttribute as String] {
      if CFGetTypeID(cgColorObj as CFTypeRef) == CGColor.typeID {
        let cgColor = unsafeBitCast(cgColorObj as AnyObject, to: CGColor.self)
        #if canImport(UIKit)
          return UIColor(cgColor: cgColor)
        #else
          return UIColor(cgColor: cgColor)
        #endif
      }
    }
    return nil
  }

  /// The background stroke width
  @objc(cmk_backgroundStrokeWidth)
  func cmk_backgroundStrokeWidth() -> CGFloat {
    return (self[CMKBackgroundStrokeWidthAttribute as String] as? NSNumber)?.doubleValue.toCGFloat
      ?? 0
  }

  /// The background corner radius
  @objc(cmk_backgroundCornerRadius)
  func cmk_backgroundCornerRadius() -> CGFloat {
    return (self[CMKBackgroundCornerRadiusAttribute as String] as? NSNumber)?.doubleValue.toCGFloat
      ?? 0
  }
}

extension Double {
  fileprivate var toCGFloat: CGFloat { CGFloat(self) }
}

#endif
