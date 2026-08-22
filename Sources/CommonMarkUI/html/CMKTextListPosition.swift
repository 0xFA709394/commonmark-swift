#if canImport(UIKit)
import Foundation

/// Marker position for a `CMKTextList` — mirrors the CSS `list-style-position` property.
enum CMKTextListPosition: Int {
  case outside = 0
  case inside = 1
  case inherit = 2
}

#endif
