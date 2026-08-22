#if canImport(UIKit)
import Foundation

/// Methods to implement for attachments to support output to HTML.
@objc(CMKTextAttachmentHTMLPersistence)
protocol TextAttachmentHTMLPersistence {
  /// Creates a HTML representation of the receiver
  func stringByEncodingAsHTML() -> String
}

#endif
