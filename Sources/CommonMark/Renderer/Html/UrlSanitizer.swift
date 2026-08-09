/// Sanitizes urls for img and a elements by whitelisting protocols. This is intended to prevent
/// XSS payloads like [Click this totally safe url](javascript:document.xss=true;)
///
/// Implementation based on OWASP java-html-sanitizer FilterUrlByProtocolAttributePolicy.
///
/// 移植自 org.commonmark.renderer.html.UrlSanitizer
public protocol UrlSanitizer {
    /// Sanitize a url for use in the href attribute of a `Link`.
    ///
    /// - Parameter url: Link to sanitize
    /// - Returns: Sanitized link
    func sanitizeLinkUrl(_ url: String) -> String

    /// Sanitize a url for use in the src attribute of an `Image`.
    ///
    /// - Parameter url: Link to sanitize
    /// - Returns: Sanitized link
    func sanitizeImageUrl(_ url: String) -> String
}
