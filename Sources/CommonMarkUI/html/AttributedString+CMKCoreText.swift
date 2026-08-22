#if canImport(UIKit)
import Foundation

#if canImport(UIKit)
  import UIKit
#elseif canImport(AppKit)
  import AppKit
#endif

#if canImport(SwiftUI)
  import SwiftUI
#endif

// MARK: - Attribute Keys

/// Attribute keys for CMKCoreText custom attributes, bridging them into Swift's
/// `AttributedString` system so they survive an `NSAttributedString` → `AttributedString`
/// conversion.

enum CMKAttachmentParagraphSpacingKey: AttributedStringKey {
  typealias Value = Double
  static let name = CMKAttachmentParagraphSpacingAttribute
}

enum CMKLinkHighlightColorKey: AttributedStringKey {
  typealias Value = UIColor
  static let name = CMKLinkHighlightColorAttribute
}

enum CMKAnchorKey: AttributedStringKey {
  typealias Value = String
  static let name = CMKAnchorAttribute
}

enum CMKGUIDKey: AttributedStringKey {
  typealias Value = String
  static let name = CMKGUIDAttribute
}

enum CMKHeaderLevelKey: AttributedStringKey {
  typealias Value = Int
  static let name = CMKHeaderLevelAttribute
}

enum CMKShadowsKey: AttributedStringKey {
  typealias Value = NSArray
  static let name = CMKShadowsAttribute
}

enum CMKHorizontalRuleStyleKey: AttributedStringKey {
  typealias Value = Bool
  static let name = CMKHorizontalRuleStyleAttribute
}

/// The text blocks containing a run, outermost first — plain ``TextBlock`` for padded
/// or backgrounded blocks, ``TextTableBlock`` for table cells.
enum CMKTextBlocksKey: ObjectiveCConvertibleAttributedStringKey {
  typealias Value = [TextBlock]
  typealias ObjectiveCValue = NSArray

  static let name = CMKTextBlocksAttribute

  static func objectiveCValue(for value: [TextBlock]) throws -> NSArray {
    return value as NSArray
  }

  static func value(for object: NSArray) throws -> [TextBlock] {
    guard let blocks = object as? [TextBlock] else {
      throw CocoaError(.coderInvalidValue)
    }
    return blocks
  }
}

enum CMKFieldKey: AttributedStringKey {
  typealias Value = String
  static let name = CMKFieldAttribute
}

enum CMKCustomAttributesKey: AttributedStringKey {
  typealias Value = NSDictionary
  static let name = CMKCustomAttributesAttribute
}

enum CMKAscentMultiplierKey: AttributedStringKey {
  typealias Value = Double
  static let name = CMKAscentMultiplierAttribute
}

enum CMKBackgroundStrokeColorKey: AttributedStringKey {
  typealias Value = UIColor
  static let name = CMKBackgroundStrokeColorAttribute
}

enum CMKBackgroundStrokeWidthKey: AttributedStringKey {
  typealias Value = Double
  static let name = CMKBackgroundStrokeWidthAttribute
}

enum CMKBackgroundCornerRadiusKey: AttributedStringKey {
  typealias Value = Double
  static let name = CMKBackgroundCornerRadiusAttribute
}

// MARK: - Attribute Scope

/// The CMKCoreText attribute scope, containing all custom attributes plus the
/// standard UIKit (or AppKit) and SwiftUI scopes.
struct CMKCoreTextAttributes: AttributeScope {
  let attachmentParagraphSpacing: CMKAttachmentParagraphSpacingKey
  let linkHighlightColor: CMKLinkHighlightColorKey
  let anchor: CMKAnchorKey
  let guid: CMKGUIDKey
  let headerLevel: CMKHeaderLevelKey
  let shadows: CMKShadowsKey
  let horizontalRuleStyle: CMKHorizontalRuleStyleKey
  let textBlocks: CMKTextBlocksKey
  let field: CMKFieldKey
  let customAttributes: CMKCustomAttributesKey
  let ascentMultiplier: CMKAscentMultiplierKey
  let backgroundStrokeColor: CMKBackgroundStrokeColorKey
  let backgroundStrokeWidth: CMKBackgroundStrokeWidthKey
  let backgroundCornerRadius: CMKBackgroundCornerRadiusKey

  #if canImport(UIKit)
    let uiKit: AttributeScopes.UIKitAttributes
  #elseif canImport(AppKit)
    let appKit: AttributeScopes.AppKitAttributes
  #endif

  #if canImport(SwiftUI)
    let swiftUI: AttributeScopes.SwiftUIAttributes
  #endif
}

extension AttributeScopes {
  /// CMKCoreText custom attributes, including standard UIKit/AppKit and SwiftUI scopes.
  var cmkCoreText: CMKCoreTextAttributes.Type { CMKCoreTextAttributes.self }
}

extension AttributeDynamicLookup {
  subscript<T: AttributedStringKey>(
    dynamicMember keyPath: KeyPath<CMKCoreTextAttributes, T>
  ) -> T {
    self[T.self]
  }
}

// MARK: - Convenience Initializers

extension AttributedString {

  /// Creates an `AttributedString` from HTML data, preserving all CMKCoreText custom attributes.
  ///
  /// Basic text styling (fonts, colors, links) renders natively in SwiftUI `Text`.
  /// CMKCoreText-specific attributes (text blocks, header levels, anchors, etc.) are preserved
  /// in the attribute runs for custom view implementations.
  ///
  /// - Parameters:
  ///   - htmlData: The HTML content as `Data`.
  ///   - options: CMKCoreText builder options (e.g. base URL, default font, stylesheet).
  /// - Throws: `CocoaError(.fileReadCorruptFile)` if parsing fails.
  init(htmlData data: Data, options: [String: Any] = [:]) throws {
    guard let nsAttributedString = NSAttributedString(
      htmlData: data, options: options, documentAttributes: nil)
    else {
      throw CocoaError(.fileReadCorruptFile)
    }

    self = try AttributedString(nsAttributedString, including: \.cmkCoreText)
  }

  /// Creates an `AttributedString` from HTML data asynchronously, with cancellation support.
  ///
  /// - Parameters:
  ///   - htmlData: The HTML content as `Data`.
  ///   - options: CMKCoreText builder options.
  /// - Throws: `CocoaError(.fileReadCorruptFile)` if parsing fails, `CancellationError` if cancelled.
  init(htmlData data: Data, options: [String: Any] = [:]) async throws {
    guard let builder = HTMLAttributedStringBuilder(html: data, options: options) else {
      throw CocoaError(.fileReadCorruptFile)
    }

    guard let nsAttributedString = await builder.generatedAttributedString() else {
      throw CocoaError(.fileReadCorruptFile)
    }

    self = try AttributedString(nsAttributedString, including: \.cmkCoreText)
  }
}

#endif
