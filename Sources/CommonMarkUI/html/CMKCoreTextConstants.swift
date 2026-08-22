#if canImport(UIKit)
import Foundation

#if canImport(UIKit)
  import UIKit
#elseif canImport(AppKit)
  import AppKit
#endif

// MARK: - Unicode Characters

let UNICODE_OBJECT_PLACEHOLDER = "\u{fffc}"
let UNICODE_LINE_FEED = "\u{2028}"

// MARK: - Unicode Spaces

let UNICODE_NON_BREAKING_SPACE = "\u{00a0}"
let UNICODE_OGHAM_SPACE_MARK = "\u{1680}"
let UNICODE_MONGOLIAN_VOWEL_SEPARATOR = "\u{180e}"
let UNICODE_EN_QUAD = "\u{2000}"
let UNICODE_EM_QUAD = "\u{2001}"
let UNICODE_EN_SPACE = "\u{2002}"
let UNICODE_EM_SPACE = "\u{2003}"
let UNICODE_THREE_PER_EM_SPACE = "\u{2004}"
let UNICODE_FOUR_PER_EM_SPACE = "\u{2005}"
let UNICODE_SIX_PER_EM_SPACE = "\u{2006}"
let UNICODE_FIGURE_SPACE = "\u{2007}"
let UNICODE_PUNCTUATION_SPACE = "\u{2008}"
let UNICODE_THIN_SPACE = "\u{2009}"
let UNICODE_HAIR_SPACE = "\u{200a}"
let UNICODE_ZERO_WIDTH_SPACE = "\u{200b}"
let UNICODE_NARROW_NO_BREAK_SPACE = "\u{202f}"
let UNICODE_MEDIUM_MATHEMATICAL_SPACE = "\u{205f}"
let UNICODE_IDEOGRAPHIC_SPACE = "\u{3000}"
let UNICODE_ZERO_WIDTH_NO_BREAK_SPACE = "\u{feff}"

// MARK: - Standard Options
//
// On AppKit, .baseURL / .textEncodingName / .textSizeMultiplier are provided
// by the system.  On UIKit and other platforms they don't exist, so we add
// them with matching raw values for cross-platform consistency.

#if !canImport(AppKit) || targetEnvironment(macCatalyst)
extension NSAttributedString.DocumentReadingOptionKey {
  /// Base URL used to resolve relative links and resources when parsing HTML.
  static let baseURL = NSAttributedString.DocumentReadingOptionKey("BaseURL")

  /// IANA text encoding name used when decoding HTML data.
  static let textEncodingName = NSAttributedString.DocumentReadingOptionKey(
    "TextEncodingName")

  /// Scale factor applied to HTML font sizes on import.
  static let textSizeMultiplier = NSAttributedString.DocumentReadingOptionKey(
    "TextSizeMultiplier")
}
#endif

let NSBaseURLDocumentOption: String =
  NSAttributedString.DocumentReadingOptionKey.baseURL.rawValue
let NSTextEncodingNameDocumentOption: String =
  NSAttributedString.DocumentReadingOptionKey.textEncodingName.rawValue
let NSTextSizeMultiplierDocumentOption: String =
  NSAttributedString.DocumentReadingOptionKey.textSizeMultiplier.rawValue

// MARK: - Custom Options

extension NSAttributedString.DocumentReadingOptionKey {
  /// Maximum image size (`NSValue` wrapping a `CGSize`).
  static let maxImageSize = NSAttributedString.DocumentReadingOptionKey("CMKMaxImageSize")

  /// Default font family name (`String`).
  static let defaultFontFamily = NSAttributedString.DocumentReadingOptionKey(
    "CMKDefaultFontFamily")

  /// Default font name (`String`).
  static let defaultFontName = NSAttributedString.DocumentReadingOptionKey(
    "CMKDefaultFontName")

  /// Default font size in points (`Double`).
  static let defaultFontSize = NSAttributedString.DocumentReadingOptionKey(
    "CMKDefaultFontSize")

  /// Default font descriptor (`CoreTextFontDescriptor`).
  static let defaultFontDescriptor = NSAttributedString.DocumentReadingOptionKey(
    "CMKDefaultFontDescriptor")

  /// Default text color (`UIColor`).
  static let defaultTextColor = NSAttributedString.DocumentReadingOptionKey(
    "CMKDefaultTextColor")

  /// Default link color (`UIColor`).
  static let defaultLinkColor = NSAttributedString.DocumentReadingOptionKey(
    "CMKDefaultLinkColor")

  /// Default link highlight color (`UIColor`).
  static let defaultLinkHighlightColor = NSAttributedString.DocumentReadingOptionKey(
    "CMKDefaultLinkHighlightColor")

  /// Whether links should be decorated with underline (`Bool`).
  static let defaultLinkDecoration = NSAttributedString.DocumentReadingOptionKey(
    "CMKDefaultLinkDecoration")

  /// Default text alignment (`Int` from `CTTextAlignment`).
  static let defaultTextAlignment = NSAttributedString.DocumentReadingOptionKey(
    "CMKDefaultTextAlignment")

  /// Default line-height multiplier (`Double`).
  static let defaultLineHeightMultiplier = NSAttributedString.DocumentReadingOptionKey(
    "CMKDefaultLineHeightMultiplier")

  /// Default first-line head indent in pixels (`Int`).
  static let defaultFirstLineHeadIndent = NSAttributedString.DocumentReadingOptionKey(
    "CMKDefaultFirstLineHeadIndent")

  /// Default head indent in pixels (`Int`).
  static let defaultHeadIndent = NSAttributedString.DocumentReadingOptionKey(
    "CMKDefaultHeadIndent")

  /// Default CSS stylesheet (`CSSStylesheet`).
  static let defaultStyleSheet = NSAttributedString.DocumentReadingOptionKey(
    "CMKDefaultStyleSheet")

  /// Whether to use iOS 6-era attributes (`Bool`).
  static let useiOS6Attributes = NSAttributedString.DocumentReadingOptionKey(
    "CMKUseiOS6Attributes")

  /// Whether to process custom HTML attributes (`Bool`).
  static let processCustomHTMLAttributes = NSAttributedString.DocumentReadingOptionKey(
    "CMKProcessCustomHTMLAttributes")

  /// Whether to ignore inline CSS styles (`Bool`).
  static let ignoreInlineStyles = NSAttributedString.DocumentReadingOptionKey(
    "CMKIgnoreInlineStyles")

  /// Whether to preserve trailing whitespace in the document (`Bool`).
  static let documentPreserveTrailingSpaces = NSAttributedString.DocumentReadingOptionKey(
    "CMKDocumentPreserveTrailingSpaces")

  /// A callback block executed whenever content is about to be flushed to
  /// the output string during HTML parsing. The block receives the
  /// `HTMLElement` that is about to be flushed and may modify it before
  /// it is converted to an attributed string.
  static let willFlushBlockCallBack = NSAttributedString.DocumentReadingOptionKey(
    "CMKWillFlushBlockCallBack")
}

let CMKMaxImageSize: String =
  NSAttributedString.DocumentReadingOptionKey.maxImageSize.rawValue
let CMKDefaultFontFamily: String =
  NSAttributedString.DocumentReadingOptionKey.defaultFontFamily.rawValue
let CMKDefaultFontName: String =
  NSAttributedString.DocumentReadingOptionKey.defaultFontName.rawValue
let CMKDefaultFontSize: String =
  NSAttributedString.DocumentReadingOptionKey.defaultFontSize.rawValue
let CMKDefaultFontDescriptor: String =
  NSAttributedString.DocumentReadingOptionKey.defaultFontDescriptor.rawValue
let CMKDefaultTextColor: String =
  NSAttributedString.DocumentReadingOptionKey.defaultTextColor.rawValue
let CMKDefaultLinkColor: String =
  NSAttributedString.DocumentReadingOptionKey.defaultLinkColor.rawValue
let CMKDefaultLinkHighlightColor: String =
  NSAttributedString.DocumentReadingOptionKey.defaultLinkHighlightColor.rawValue
let CMKDefaultLinkDecoration: String =
  NSAttributedString.DocumentReadingOptionKey.defaultLinkDecoration.rawValue
let CMKDefaultTextAlignment: String =
  NSAttributedString.DocumentReadingOptionKey.defaultTextAlignment.rawValue
let CMKDefaultLineHeightMultiplier: String =
  NSAttributedString.DocumentReadingOptionKey.defaultLineHeightMultiplier.rawValue
let CMKDefaultFirstLineHeadIndent: String =
  NSAttributedString.DocumentReadingOptionKey.defaultFirstLineHeadIndent.rawValue
let CMKDefaultHeadIndent: String =
  NSAttributedString.DocumentReadingOptionKey.defaultHeadIndent.rawValue
let CMKDefaultStyleSheet: String =
  NSAttributedString.DocumentReadingOptionKey.defaultStyleSheet.rawValue
let CMKUseiOS6Attributes: String =
  NSAttributedString.DocumentReadingOptionKey.useiOS6Attributes.rawValue
let CMKProcessCustomHTMLAttributes: String =
  NSAttributedString.DocumentReadingOptionKey.processCustomHTMLAttributes.rawValue
let CMKIgnoreInlineStylesOption: String =
  NSAttributedString.DocumentReadingOptionKey.ignoreInlineStyles.rawValue
let CMKDocumentPreserveTrailingSpaces: String =
  NSAttributedString.DocumentReadingOptionKey.documentPreserveTrailingSpaces.rawValue
let CMKWillFlushBlockCallBack: String =
  NSAttributedString.DocumentReadingOptionKey.willFlushBlockCallBack.rawValue

// MARK: - Attributed String Attribute Constants

/// Legacy attribute key for the list-stack array. **Read-only / legacy.** New CMKCoreText
/// output stores the list array on `NSParagraphStyle.textLists` instead. This key is kept
/// so that attributed strings persisted under the pre-migration scheme can still be read
/// (see `NSMutableAttributedString.cmk_migrateLegacyListAttribute()`), but CMKCoreText no
/// longer writes it on emission.
let CMKTextListsAttribute: String = "CMKTextLists"
let CMKAttachmentParagraphSpacingAttribute: String = "CMKAttachmentParagraphSpacing"
let CMKLinkAttribute: String = "NSLink"
let CMKLinkHighlightColorAttribute: String = "CMKLinkHighlightColor"
let CMKAnchorAttribute: String = "CMKAnchor"
let CMKGUIDAttribute: String = "CMKGUID"
let CMKHeaderLevelAttribute: String = "CMKHeaderLevel"
let CMKStrikeOutAttribute: String = NSAttributedString.Key.strikethroughStyle.rawValue
let CMKBackgroundColorAttribute: String = NSAttributedString.Key.backgroundColor.rawValue
let CMKShadowsAttribute: String = "CMKShadows"
let CMKHorizontalRuleStyleAttribute: String = "CMKHorizontalRuleStyle"
let CMKTextBlocksAttribute: String = "CMKTextBlocks"
let CMKFieldAttribute: String = "CMKField"
let CMKCustomAttributesAttribute: String = "CMKCustomAttributes"
let CMKAscentMultiplierAttribute: String = "CMKAscentMultiplierAttribute"
let CMKBackgroundStrokeColorAttribute: String = "CMKBackgroundStrokeColor"
let CMKBackgroundStrokeWidthAttribute: String = "CMKBackgroundStrokeWidth"
let CMKBackgroundCornerRadiusAttribute: String = "CMKBackgroundCornerRadius"
let CMKArchivingAttribute: String = "CMKArchivingAttribute"

/// `NSNumber` wrapping a `CMKHTMLElementFloatStyle` raw value. Marks content that is
/// taken out of the normal flow and floated to the left or right content edge during
/// layout; following text wraps around it. On a floated image the attribute sits on
/// the object placeholder character, on a floated block it spans the block's output.
let CMKFloatStyleAttribute: String = "CMKFloatStyle"

/// `NSNumber` wrapping the explicit CSS width (in points) of a floated block.
/// Absent when the float should shrink-to-fit its content.
let CMKFloatWidthAttribute: String = "CMKFloatWidth"

/// `NSNumber` wrapping a `CMKHTMLElementClearStyle` raw value. The marked paragraph
/// starts below previously floated content on the indicated side(s).
let CMKClearFloatsAttribute: String = "CMKClearFloats"

// MARK: - Field Constants

let CMKListPrefixField: String = "{listprefix}"

// MARK: - Exceptions

let CMKCoreTextFontDescriptorException: String = "CMKCoreTextFontDescriptorException"

// MARK: - Layouting Constants

let CGFLOAT_WIDTH_UNKNOWN: CGFloat = 16777215.0
let CGFLOAT_HEIGHT_UNKNOWN: CGFloat = 16777215.0

// MARK: - Macros as Functions

/// Checks if a character is whitespace (space, tab, or line ending)
func IS_WHITESPACE(_ c: unichar) -> Bool {
  return c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0B || c == 0x0C || c == 0x0D || c == 0x85
}

#endif
