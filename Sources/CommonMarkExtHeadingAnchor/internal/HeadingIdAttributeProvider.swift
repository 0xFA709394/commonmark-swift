#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.heading.anchor.internal.HeadingIdAttributeProvider
final class HeadingIdAttributeProvider: AttributeProvider {

    private let idGenerator: IdGenerator

    private init(_ defaultId: String, _ prefix: String, _ suffix: String) {
        idGenerator =
            IdGenerator.builder().defaultId(defaultId).prefix(prefix).suffix(suffix).build()
    }

    static func create(_ defaultId: String, _ prefix: String, _ suffix: String) -> HeadingIdAttributeProvider {
        HeadingIdAttributeProvider(defaultId, prefix, suffix)
    }

    func setAttributes(_ node: Node, _ tagName: String, _ attributes: OrderedMap) {
        if node is Heading {
            final class TextCollector: AbstractVisitor {
                var wordList: [String] = []
                override func visit(_ text: Text) {
                    wordList.append(text.literal ?? "")
                }
                override func visit(_ code: Code) {
                    wordList.append(code.literal ?? "")
                }
            }
            let collector = TextCollector()
            node.accept(collector)

            let finalString = collector.wordList.joined().javaTrimmed().lowercased()

            attributes.put("id", idGenerator.generateId(finalString))
        }
    }
}

fileprivate extension String {
    /// 对应 Java `String.trim()`(移除两端码元值 <= U+0020 的字符)
    /// fileprivate:与 YamlSubsetParser.swift 中的同名拷贝区分,避免 CocoaPods 单模块构建重名
    func javaTrimmed() -> String {
        var view = Substring(self)
        while let first = view.first, let scalar = first.unicodeScalars.first, first.unicodeScalars.count == 1, scalar.value <= 0x20 {
            view = view.dropFirst()
        }
        while let last = view.last, let scalar = last.unicodeScalars.first, last.unicodeScalars.count == 1, scalar.value <= 0x20 {
            view = view.dropLast()
        }
        return String(view)
    }
}
