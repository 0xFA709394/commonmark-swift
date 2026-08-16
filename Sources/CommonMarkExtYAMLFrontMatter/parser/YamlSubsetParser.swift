#if !COCOAPODS
import CommonMark
#endif
import Foundation

/// 移植自 org.commonmark.ext.front.matter.parser.YamlSubsetParser
public final class YamlSubsetParser: FrontMatterParser {
    /// Java: "^[ ]{0,3}([A-Za-z0-9._-]+):\\s*(.*)"(\s → ASCII 空白展开)
    private static let regexMetadata = try! NSRegularExpression(
        pattern: "^[ ]{0,3}([A-Za-z0-9._-]+):[ \t\n\u{B}\u{C}\r]*(.*)")
    /// Java: "^[ ]+-\\s*(.*)"
    private static let regexMetadataList = try! NSRegularExpression(pattern: "^[ ]+-[ \t\n\u{B}\u{C}\r]*(.*)")
    /// Java: "^\\s*(.*)"
    private static let regexMetadataLiteral = try! NSRegularExpression(pattern: "^[ \t\n\u{B}\u{C}\r]*(.*)")

    private var inLiteral = false
    private var currentKey: String?
    private var currentValues: [String] = []

    public init() {}

    public func onNextLine(_ block: YamlFrontMatterBlock, _ line: SourceLine) {
        let content = line.content
        let fullRange = NSRange(location: 0, length: content.utf16Count)
        // Java matcher.matches() = 全串匹配
        if let matcher = YamlSubsetParser.regexMetadata.firstMatch(in: content, range: fullRange),
            matcher.range == fullRange
        {
            if currentKey != nil {
                block.appendChild(createNode())
            }

            inLiteral = false
            currentKey = YamlSubsetParser.group(1, of: matcher, in: content)
            currentValues = []
            let value = YamlSubsetParser.group(2, of: matcher, in: content)
            if value == "|" {
                inLiteral = true
            } else if value != "" {
                currentValues.append(YamlSubsetParser.parseString(value))
            }
        } else {
            if inLiteral {
                if let matcher = YamlSubsetParser.regexMetadataLiteral.firstMatch(
                    in: content, range: fullRange),
                    matcher.range == fullRange
                {
                    if currentValues.count == 1 {
                        currentValues[0].append("\n")
                        currentValues[0].append(YamlSubsetParser.group(1, of: matcher, in: content).javaTrimmed())
                    } else {
                        currentValues.append(YamlSubsetParser.group(1, of: matcher, in: content).javaTrimmed())
                    }
                }
            } else {
                if let matcher = YamlSubsetParser.regexMetadataList.firstMatch(
                    in: content, range: fullRange),
                    matcher.range == fullRange
                {
                    let value = YamlSubsetParser.group(1, of: matcher, in: content)
                    currentValues.append(YamlSubsetParser.parseString(value))
                }
            }
        }
    }

    public func onEndingSeparator(_ block: YamlFrontMatterBlock, _ separator: SourceLine) -> SeparatorRole {
        if currentKey != nil {
            block.appendChild(createNode())
        }
        return .blockEnd
    }

    private func createNode() -> YamlFrontMatterNode {
        YamlFrontMatterNode(currentKey!, currentValues)
    }

    private static func parseString(_ s: String) -> String {
        // Limited parsing of https://yaml.org/spec/1.2.2/#73-flow-scalar-styles
        // We assume input is well-formed and otherwise treat it as a plain string. In a real
        // parser, e.g. `'foo` would be invalid because it's missing a trailing `'`.
        if s.hasPrefix("'") && s.hasSuffix("'") {
            let inner = s.utf16Substring(from: 1, to: s.utf16Count - 1)
            return inner.replacingOccurrences(of: "''", with: "'")
        } else if s.hasPrefix("\"") && s.hasSuffix("\"") {
            let inner = s.utf16Substring(from: 1, to: s.utf16Count - 1)
            // Only support escaped `\` and `"`, nothing else.
            return inner.replacingOccurrences(of: "\\\"", with: "\"")
                .replacingOccurrences(of: "\\\\", with: "\\")
        } else {
            return s
        }
    }

    private static func group(_ index: Int, of match: NSTextCheckingResult, in s: String) -> String {
        let range = match.range(at: index)
        if range.location == NSNotFound { return "" }
        return s.utf16Substring(from: range.location, to: NSMaxRange(range))
    }

    public final class Factory: FrontMatterParserFactory {
        public init() {}
        public func create() -> any FrontMatterParser {
            YamlSubsetParser()
        }
    }
}

fileprivate extension String {
    /// 对应 Java `String.trim()`(移除两端码元值 <= U+0020 的字符)
    /// fileprivate:与 HeadingIdAttributeProvider.swift 中的同名拷贝区分,避免 CocoaPods 单模块构建重名
    func javaTrimmed() -> String {
        var view = Substring(self)
        while let first = view.first, let scalar = first.unicodeScalars.first,
            first.unicodeScalars.count == 1, scalar.value <= 0x20
        {
            view = view.dropFirst()
        }
        while let last = view.last, let scalar = last.unicodeScalars.first,
            last.unicodeScalars.count == 1, scalar.value <= 0x20
        {
            view = view.dropLast()
        }
        return String(view)
    }
}
