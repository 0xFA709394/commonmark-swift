#if canImport(UIKit)
import Foundation

/// Specialized subclass of HTMLElement representing a style block.
class StylesheetHTMLElement: HTMLElement {

  override func attributedString() -> NSAttributedString? {
    return nil
  }

  /// Parses the text children and assembles the resulting stylesheet.
  func stylesheet() -> CSSStylesheet {
    let text = self.text()
    return CSSStylesheet(styleBlock: text)
  }
}

#endif
