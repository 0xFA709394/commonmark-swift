#if canImport(UIKit)
import CoreText
import Foundation

#if canImport(UIKit)
  import UIKit
  import ImageIO
#elseif canImport(AppKit)
  import AppKit
#endif

#if canImport(UIKit)
  private func _dtAnimatedGIFFrameDuration(_ source: CGImageSource, _ index: Int) -> Int {
    var frameDuration = 10
    guard
      let frameProperties = CGImageSourceCopyPropertiesAtIndex(source, index, nil)
        as? [String: Any],
      let gifProperties = frameProperties[kCGImagePropertyGIFDictionary as String] as? [String: Any]
    else {
      return frameDuration
    }

    if let unclampedDelay = gifProperties[kCGImagePropertyGIFUnclampedDelayTime as String]
      as? NSNumber
    {
      frameDuration = Int(unclampedDelay.floatValue * 100)
    } else if let delay = gifProperties[kCGImagePropertyGIFDelayTime as String] as? NSNumber {
      frameDuration = Int(delay.floatValue * 100)
    }

    if frameDuration < 1 { frameDuration = 10 }
    return frameDuration
  }

  private func _dtGCD(_ a: Int, _ b: Int) -> Int {
    var a = a
    var b = b
    if a < b { swap(&a, &b) }
    let r = a % b
    return r != 0 ? _dtGCD(b, r) : b
  }

  private func _dtAnimatedGIFFromFile(_ path: String) -> UIImage? {
    let url = URL(fileURLWithPath: path)
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }

    let count = CGImageSourceGetCount(source)
    if count <= 1 {
      return nil
    }

    var gcf = _dtAnimatedGIFFrameDuration(source, 0)
    for i in 1..<count {
      gcf = _dtGCD(gcf, _dtAnimatedGIFFrameDuration(source, i))
    }

    var frames = [UIImage]()
    for i in 0..<count {
      guard let cgImage = CGImageSourceCreateImageAtIndex(source, i, nil) else { continue }
      let frame = UIImage(cgImage: cgImage)
      let repeatCount = _dtAnimatedGIFFrameDuration(source, i) / gcf
      for _ in 0..<repeatCount {
        frames.append(frame)
      }
    }

    let duration = TimeInterval(frames.count) * TimeInterval(gcf) / 100.0
    return UIImage.animatedImage(with: frames, duration: duration)
  }
#endif

/// Thread-safe image cache shared across all `ImageTextAttachment` instances.
private let imageCache: SendableCache<NSString, UIImage> = .init()

/// Sendable wrapper around NSCache, which is thread-safe but lacks Sendable conformance.
private final class SendableCache<Key: AnyObject, Value: AnyObject>: @unchecked Sendable {
  private let cache = NSCache<Key, Value>()
  func object(forKey key: Key) -> Value? { cache.object(forKey: key) }
  func setObject(_ obj: Value, forKey key: Key) { cache.setObject(obj, forKey: key) }
}

/// A specialized subclass in the TextAttachment class cluster to represent an embedded image.
@objc(CMKImageTextAttachment)
class ImageTextAttachment: TextAttachment, TextAttachmentDrawing, TextAttachmentHTMLPersistence
{

  private var _image: UIImage?

  /// 远程图占位缓存(尺寸变化时失效重建)。
  private var _placeholderImage: UIImage?
  private var _placeholderSize: CGSize = .zero

  // MARK: - NSCoding

  // 覆盖了 init(coder:) 的子类必须重新声明 supportsSecureCoding(仅继承不够)
  override class var supportsSecureCoding: Bool { true }

  required init?(coder aDecoder: NSCoder) {
    super.init(coder: aDecoder)
    _image = aDecoder.decodeObject(of: UIImage.self, forKey: "image") as? UIImage
  }

  override func encode(with aCoder: NSCoder) {
    super.encode(with: aCoder)
    aCoder.encode(_image, forKey: "image")
  }

  override init(data contentData: Data?, ofType uti: String?) {
    super.init(data: contentData, ofType: uti)
  }

  @objc init(image: UIImage) {
    super.init(data: nil, ofType: nil)
    self.image = image
  }

  override func configured(with element: HTMLElement, options: [String: Any]?) -> Self {
    let result = super.configured(with: element, options: options)
    result._decodeImage(from: element, options: options)
    return result
  }

  // MARK: - Image Decoding

  private func _decodeImage(from element: HTMLElement, options: [String: Any]?) {
    let baseURL = options?[NSBaseURLDocumentOption] as? URL
    let src = element.attributes?["src"]


    var contentURL: URL? = nil

    // decode content URL
    if let src = src, !src.isEmpty {
      if src.hasPrefix("data:") {
        let cleanStr = src.components(separatedBy: .whitespacesAndNewlines).joined()

        let dataURL = URL(string: cleanStr)

        // try native decoding first
        var decodedData: Data? = nil
        if let dataURL = dataURL {
          decodedData = try? Data(contentsOf: dataURL)
        }

        // try own base64 decoding
        if decodedData == nil {
          if let range = cleanStr.range(of: "base64,") {
            let encodedData = String(cleanStr[range.upperBound...])
            decodedData = Data(base64Encoded: encodedData, options: .ignoreUnknownCharacters)
          }
        }

        // if we have image data, get the default display size
        if let decodedData = decodedData {
          var decodedImage = UIImage(data: decodedData)

          // we don't know the content scale from such images, need to infer it from size in style
          if let stylesStr = element.attributes?["style"] {
            let attributes = stylesStr.dictionaryOfCSSStyles() as? [String: String]

            if let widthStr = attributes?["width"],
              let heightStr = attributes?["height"],
              widthStr.hasSuffix("px"), heightStr.hasSuffix("px")
            {

              var sizeAccordingToStyle = CGSize.zero
              sizeAccordingToStyle.width = (widthStr as NSString).pixelSizeOfCSSMeasure(
                relativeToCurrentTextSize: 0, textScale: 1)
              sizeAccordingToStyle.height = (heightStr as NSString).pixelSizeOfCSSMeasure(
                relativeToCurrentTextSize: 0, textScale: 1)

              if let currentImage = decodedImage,
                sizeAccordingToStyle.width != 0,
                sizeAccordingToStyle.width < currentImage.size.width,
                sizeAccordingToStyle.height != 0,
                sizeAccordingToStyle.height < currentImage.size.height
              {

                let scale = round(currentImage.size.width / sizeAccordingToStyle.width)

                if scale >= 2.0 && scale <= 5.0 {
                  #if canImport(UIKit)
                    decodedImage = UIImage(
                      cgImage: currentImage.cgImage!, scale: scale,
                      orientation: currentImage.imageOrientation)
                  #else
                    currentImage.size = sizeAccordingToStyle
                  #endif
                }
              }
            }
          }

          self.image = decodedImage
          // prevent remote loading of image
          self.contentURL = nil
        }
      } else {
        // normal URL
        contentURL = URL(string: src)

        if contentURL == nil {
          let encoded = src.addingHTMLEntities()
          contentURL = URL(string: encoded, relativeTo: baseURL)
        }

        if contentURL == nil {
          let encoded = src.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)
          if let encoded = encoded {
            contentURL = URL(string: encoded)
          }
        }

        if contentURL?.scheme == nil {
          // possibly a relative url
          if let baseURL = baseURL {
            if baseURL.isFileURL {
              contentURL = baseURL.appendingPathComponent(src)
            } else {
              contentURL = URL(string: src, relativeTo: baseURL)
            }

            if let fileURL = contentURL?.standardizedFileURL,
              fileURL.isFileURL,
              !FileManager.default.fileExists(atPath: fileURL.path),
              let scaleVariantURL = Self.scaleVariantURL(forMissingFileURL: fileURL)
            {
              contentURL = scaleVariantURL
            }
          } else {
            // file in app bundle
            let bundle = Bundle(for: type(of: self))
            if let path = bundle.path(forResource: src, ofType: nil) {
              contentURL = URL(fileURLWithPath: path)
            } else {
              let bundle2 = Bundle(for: TextAttachment.self)
              if let path = bundle2.path(forResource: src, ofType: nil) {
                contentURL = URL(fileURLWithPath: path)
              }
            }
          }
        }
      }
    }

    // if it's a local file we need to inspect it to get its dimensions
    if displaySize.width == 0 || displaySize.height == 0 {
      var checkImage = _image

      // let's check if we have a cached image
      if _image == nil, let urlStr = contentURL?.absoluteString {
        checkImage = imageCache.object(forKey: urlStr as NSString)
      }

      if checkImage == nil {
        // only local files we can directly load without punishment
        if let contentURL = contentURL, contentURL.isFileURL {
          #if canImport(UIKit)
            let ext = contentURL.pathExtension.lowercased()
            if ext == "gif" {
              checkImage = _dtAnimatedGIFFromFile(contentURL.path)
            }
          #endif
          if checkImage == nil {
            checkImage = UIImage(contentsOfFile: contentURL.path)
          }
        }

        // cache that for later
        if let checkImage = checkImage, let urlStr = contentURL?.absoluteString {
          imageCache.setObject(checkImage, forKey: urlStr as NSString)
        }
      }

      // we have an image, so we can set the original size and default display size
      if let checkImage = checkImage {
        self.contentURL = nil
        _updateSizes(from: checkImage)
      }
    }

    // only remote images should have a URL
    self.contentURL = contentURL
  }

  private static func scaleVariantURL(forMissingFileURL fileURL: URL) -> URL? {
    let directoryURL = fileURL.deletingLastPathComponent()
    let baseName = fileURL.deletingPathExtension().lastPathComponent
    let pathExtension = fileURL.pathExtension

    for scale in [2, 3, 4, 5] {
      let candidateURL = directoryURL.appendingPathComponent("\(baseName)@\(scale)x").appendingPathExtension(pathExtension)
      if FileManager.default.fileExists(atPath: candidateURL.path) {
        return candidateURL
      }
    }

    return nil
  }

  private func _updateSizes(from image: UIImage) {
    // set original size if there is none set yet
    if _originalSize.equalTo(.zero) {
      _originalSize = image.size
    } else {
      if _originalSize.width == 0 && _originalSize.height != 0 {
        let factor = _originalSize.height / image.size.height
        _originalSize.width = image.size.width * factor
      } else if _originalSize.width != 0 && _originalSize.height == 0 {
        let factor = _originalSize.width / image.size.width
        _originalSize.height = image.size.height * factor
      }
    }

    // initial display size matches original
    if displaySize.equalTo(.zero) {
      setDisplaySize(_originalSize, withMaxDisplaySize: _maxImageSize)
    } else {
      if displaySize.width == 0 && displaySize.height != 0 {
        var newDisplaySize = displaySize
        let factor = displaySize.height / _originalSize.height
        newDisplaySize.width = _originalSize.width * factor
        setDisplaySize(newDisplaySize, withMaxDisplaySize: _maxImageSize)
      } else if displaySize.width != 0 && displaySize.height == 0 {
        var newDisplaySize = displaySize
        let factor = displaySize.width / _originalSize.width
        newDisplaySize.height = _originalSize.height * factor
        setDisplaySize(newDisplaySize, withMaxDisplaySize: _maxImageSize)
      }
    }
  }

  // MARK: - Alternative Representations

  /// Returns a data URL representation (base64 PNG) of the image.
  @objc func dataURLRepresentation() -> String? {
    guard let image = self.image else { return nil }

    guard let data = image.dataForPNGRepresentation() else { return nil }
    let encoded = data.base64EncodedString()

    return "data:image/png;base64," + encoded
  }

  // MARK: - TextAttachmentDrawing

  @objc func draw(in rect: CGRect, context: CGContext) {
    self.image?.draw(in: rect)
  }

  // MARK: - TextAttachmentHTMLPersistence

  @objc func stringByEncodingAsHTML() -> String {
    var retString = ""
    var urlString: String?

    if let contentURL = contentURL {
      if contentURL.isFileURL {
        let path = contentURL.path

        if let range = path.range(of: ".app/") {
          urlString = String(path[range.upperBound...])
        } else {
          urlString = contentURL.absoluteString
        }
      } else {
        urlString = contentURL.relativeString
      }
    } else {
      urlString = dataURLRepresentation()
    }

    // output tag start
    retString += "<img"

    // build style for img/video
    var styleString = ""

    switch verticalAlignment {
    case .baseline:
      break
    case .top:
      styleString += "vertical-align:text-top;"
    case .center:
      styleString += "vertical-align:middle;"
    case .bottom:
      styleString += "vertical-align:text-bottom;"
    }

    if _originalSize.width > 0 {
      styleString += String(format: "width:%.0fpx;", _originalSize.width)
    }

    if _originalSize.height > 0 {
      styleString += String(format: "height:%.0fpx;", _originalSize.height)
    }

    // add local style for size, since sizes might vary quite a bit
    if !styleString.isEmpty {
      retString += " style=\"\(styleString)\""
    }

    if let urlString = urlString {
      retString += " src=\"\(urlString)\""
    }

    // attach the attributes dictionary
    if let attrs = attributes {
      var tmpAttributes = attrs
      tmpAttributes.removeValue(forKey: "src")
      tmpAttributes.removeValue(forKey: "style")
      tmpAttributes.removeValue(forKey: "width")
      tmpAttributes.removeValue(forKey: "height")

      for key in tmpAttributes.keys {
        let encodedKey = key.addingHTMLEntities()
        let value = "\(tmpAttributes[key]!)"
        let encodedValue = value.addingHTMLEntities()
        retString += " \(encodedKey)=\"\(encodedValue)\""
      }
    }

    // end
    retString += " />"

    return retString
  }

  // MARK: - Properties

  @objc override var image: UIImage? {
    get {
      if _image == nil {
        if let contentURL = contentURL {
          var cachedImage = imageCache.object(forKey: contentURL.absoluteString as NSString)

          // only local files can be loaded into cache
          if cachedImage == nil && contentURL.isFileURL {
            cachedImage = UIImage(contentsOfFile: contentURL.path)

            if let cachedImage = cachedImage {
              imageCache.setObject(cachedImage, forKey: contentURL.absoluteString as NSString)
            }
          }

          if cachedImage == nil && !contentURL.isFileURL {
            // 远程图:加载前占位(实例级缓存,避免每次 getter 离屏重绘;尺寸变化时重建)
            let size = (displaySize.width > 0 && displaySize.height > 0) ? displaySize : _originalSize
            if let placeholder = _placeholderImage, _placeholderSize == size {
              return placeholder
            }
            let placeholder = AttachmentPlaceholder.image(
              size: size, icon: "photo", tint: .secondaryLabel, label: nil)
            _placeholderImage = placeholder
            _placeholderSize = size
            return placeholder
          }

          return cachedImage
        }
      }
      return _image
    }
    set {
      if _image !== newValue {
        _image = newValue
        if let newValue = newValue {
          _updateSizes(from: newValue)
        }
      }
    }
  }

  @objc override var displaySize: CGSize {
    get { return super.displaySize }
    set { super.displaySize = newValue }
  }
}

#endif
