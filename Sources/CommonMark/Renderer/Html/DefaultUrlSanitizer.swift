/// Allows http, https, mailto, and data protocols for url. Also allows protocol relative urls,
/// and relative urls. Implementation based on OWASP java-html-sanitizer
/// FilterUrlByProtocolAttributePolicy.
///
/// 移植自 org.commonmark.renderer.html.DefaultUrlSanitizer
///
/// 安全提示:默认白名单含 `data:`(与上游一致)。`data:text/html` 链接在部分旧浏览器
/// 是可点击的 XSS 向量;如渲染不可信内容,建议用 `init(_ protocols:)` 自定义协议集
/// (去掉 data),并注意 `sanitizeUrls` 选项默认是关闭的。
public final class DefaultUrlSanitizer: UrlSanitizer {
    private let protocols: Set<String>

    public init() {
        self.protocols = ["http", "https", "mailto", "data"]
    }

    public init(_ protocols: some Sequence<String>) {
        self.protocols = Set(protocols)
    }

    public func sanitizeLinkUrl(_ url: String) -> String {
        let url = stripHtmlSpaces(url)
        protocolLoop: for i in 0..<url.utf16Count {
            switch url.charAt(i) {
            case "/", "#", "?":  // No protocol.
                break protocolLoop
            case ":":
                let `protocol` = url.utf16Substring(from: 0, to: i).lowercased()
                if !protocols.contains(`protocol`) {
                    return ""
                }
                break protocolLoop
            default:
                break
            }
        }
        return url
    }

    public func sanitizeImageUrl(_ url: String) -> String {
        sanitizeLinkUrl(url)
    }

    private func stripHtmlSpaces(_ s: String) -> String {
        var i = 0
        var n = s.utf16Count
        while n > i {
            if !isHtmlSpace(s.charAt(n - 1)) {
                break
            }
            n -= 1
        }
        while i < n {
            if !isHtmlSpace(s.charAt(i)) {
                break
            }
            i += 1
        }
        if i == 0 && n == s.utf16Count {
            return s
        }
        return s.utf16Substring(from: i, to: n)
    }

    private func isHtmlSpace(_ c: Character) -> Bool {
        switch c {
        case " ", "\t", "\n", "\u{C}", "\r":
            return true
        default:
            return false
        }
    }
}
