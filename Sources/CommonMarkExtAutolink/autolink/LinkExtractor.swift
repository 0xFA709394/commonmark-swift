/// Extracts links from input.
///
/// 移植自 org.nibor.autolink.LinkExtractor(autolink-java 0.12.0;懒迭代 → 急切数组,结果一致)
final class LinkExtractor {

    private let urlScanner: (any AutolinkScanner)?
    private let wwwScanner: (any AutolinkScanner)?
    private let emailScanner: (any AutolinkScanner)?

    private init(_ urlScanner: UrlScanner?, _ wwwScanner: WwwScanner?, _ emailScanner: EmailScanner?) {
        self.urlScanner = urlScanner
        self.wwwScanner = wwwScanner
        self.emailScanner = emailScanner
    }

    static func builder() -> Builder {
        Builder()
    }

    /// Extract spans from the input text. A span is a substring of the input and represents
    /// either a link (see `LinkSpan`) or plain text outside a link.
    func extractSpans(_ input: String) -> [any Span] {
        var spans: [any Span] = []
        var index = 0
        for link in extractLinks(input) {
            if index < link.beginIndex {
                // text before link
                spans.append(SpanImpl(beginIndex: index, endIndex: link.beginIndex))
            }
            spans.append(link)
            index = link.endIndex
        }
        if index < input.utf16Count {
            spans.append(SpanImpl(beginIndex: index, endIndex: input.utf16Count))
        }
        return spans
    }

    /// Extract the links from the input text.
    func extractLinks(_ input: String) -> [LinkSpan] {
        var links: [LinkSpan] = []
        var index = 0
        var rewindIndex = 0
        let length = input.utf16Count
        while index < length {
            if let scanner = trigger(input.charAt(index)) {
                if let link = scanner.scan(input, index, rewindIndex) {
                    links.append(link)
                    index = link.endIndex
                    rewindIndex = index
                    continue
                } else {
                    index += 1
                }
            } else {
                index += 1
            }
        }
        return links
    }

    private func trigger(_ c: Character) -> (any AutolinkScanner)? {
        switch c {
        case ":":
            return urlScanner
        case "@":
            return emailScanner
        case "w":
            return wwwScanner
        default:
            return nil
        }
    }

    /// Builder for configuring link extractor.
    final class Builder {

        var linkTypes: Set<LinkType> = Set(LinkType.allCases)
        var emailDomainMustHaveDot = true

        init() {}

        @discardableResult
        func linkTypes(_ linkTypes: Set<LinkType>) -> Builder {
            self.linkTypes = linkTypes
            return self
        }

        @discardableResult
        func emailDomainMustHaveDot(_ emailDomainMustHaveDot: Bool) -> Builder {
            self.emailDomainMustHaveDot = emailDomainMustHaveDot
            return self
        }

        func build() -> LinkExtractor {
            LinkExtractor(
                linkTypes.contains(.url) ? UrlScanner() : nil,
                linkTypes.contains(.www) ? WwwScanner() : nil,
                linkTypes.contains(.email) ? EmailScanner(emailDomainMustHaveDot) : nil)
        }
    }
}
