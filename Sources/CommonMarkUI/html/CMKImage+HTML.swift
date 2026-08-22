#if canImport(UIKit)
import Foundation

#if canImport(UIKit)
  import UIKit

  /// Platform-independent image type alias.

  /// Category used to have the same method available for unit testing on Mac on iOS.
  extension UIImage {

    /// Retrieve the NSData representation of a UIImage.
    /// Used to encode UIImages in CMKTextAttachments.
    /// - Returns: The PNG data representation of this image.
    @objc func dataForPNGRepresentation() -> Data? {
      return self.pngData()
    }
  }

#elseif canImport(AppKit)
  import AppKit

  /// Platform-independent image type alias.

  /// Category used to have the same method available for unit testing on Mac on iOS.
  extension NSImage {

    /// Retrieve the NSData representation of a NSImage.
    /// - Returns: The PNG data representation of this image.
    @objc func dataForPNGRepresentation() -> Data? {
      guard let tiffData = self.tiffRepresentation,
        let bitmapRep = NSBitmapImageRep(data: tiffData)
      else {
        return nil
      }
      return bitmapRep.representation(using: .png, properties: [:])
    }
  }

#endif

#endif
