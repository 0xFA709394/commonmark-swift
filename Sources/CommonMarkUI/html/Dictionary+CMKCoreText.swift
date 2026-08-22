#if canImport(UIKit)
import Foundation

#if canImport(UIKit)
  import UIKit
#elseif canImport(AppKit)
  import AppKit
#endif

// MARK: - Swift Dictionary Extensions

extension Dictionary where Key == NSAttributedString.Key, Value == Any {

  func cmk_paragraphStyle() -> CoreTextParagraphStyle? {
    return (self as NSDictionary).cmk_paragraphStyle()
  }

  func cmk_fontDescriptor() -> CoreTextFontDescriptor? {
    return (self as NSDictionary).cmk_fontDescriptor()
  }

  func cmk_foregroundColor() -> UIColor {
    return (self as NSDictionary).cmk_foregroundColor()
  }

  func cmk_backgroundColor() -> UIColor? {
    return (self as NSDictionary).cmk_backgroundColor()
  }
}

extension Dictionary where Key == String, Value == Any {

  func cmk_paragraphStyle() -> CoreTextParagraphStyle? {
    return (self as NSDictionary).cmk_paragraphStyle()
  }

  func cmk_fontDescriptor() -> CoreTextFontDescriptor? {
    return (self as NSDictionary).cmk_fontDescriptor()
  }

  func cmk_foregroundColor() -> UIColor {
    return (self as NSDictionary).cmk_foregroundColor()
  }

  func cmk_backgroundColor() -> UIColor? {
    return (self as NSDictionary).cmk_backgroundColor()
  }
}

#endif
