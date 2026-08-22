#if canImport(UIKit)
import Foundation

/// Specialized subclass of HTMLElement that represents a horizontal rule.
class HorizontalRuleHTMLElement: HTMLElement {

  override func attributesForAttributedStringRepresentation() -> NSDictionary {
    let dict =
      super.attributesForAttributedStringRepresentation().mutableCopy() as! NSMutableDictionary
    dict[NSAttributedString.Key(rawValue: CMKHorizontalRuleStyleAttribute)] = NSNumber(value: true)
    return dict
  }

  override func attributedString() -> NSAttributedString? {
    _outputLock.lock()
    defer { _outputLock.unlock() }

    let attributes = attributesForAttributedStringRepresentation()
    return NSAttributedString(
      string: "\n", attributes: attributes as? [NSAttributedString.Key: Any])
  }
}

#endif
