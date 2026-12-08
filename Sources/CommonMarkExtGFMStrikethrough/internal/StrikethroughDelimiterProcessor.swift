#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.gfm.strikethrough.internal.StrikethroughDelimiterProcessor
final class StrikethroughDelimiterProcessor: DelimiterProcessor {

    private let requireTwoTildes: Bool

    init() {
        self.requireTwoTildes = false
    }

    init(_ requireTwoTildes: Bool) {
        self.requireTwoTildes = requireTwoTildes
    }

    var openingCharacter: Character { "~" }

    var closingCharacter: Character { "~" }

    var minLength: Int { requireTwoTildes ? 2 : 1 }

    func process(_ openingRun: DelimiterRun, _ closingRun: DelimiterRun) -> Int {
        if openingRun.length == closingRun.length && openingRun.length <= 2 {
            // GitHub only accepts either one or two delimiters, but not a mix or more than that.

            let opener = openingRun.opener

            // Wrap nodes between delimiters in strikethrough.
            let openerLiteral = opener.literal ?? ""
            let delimiter =
                openingRun.length == 1
                ? openerLiteral
                : openerLiteral + openerLiteral
            let strikethrough = Strikethrough(delimiter)

            let sourceSpans = SourceSpans()
            sourceSpans.append(contentsOf: openingRun.getOpeners(openingRun.length))

            for node in Nodes.between(opener, closingRun.closer) {
                strikethrough.appendChild(node)
                sourceSpans.append(contentsOf: node.sourceSpans)
            }

            sourceSpans.append(contentsOf: closingRun.getClosers(closingRun.length))
            strikethrough.sourceSpans = sourceSpans.sourceSpans

            opener.insertAfter(strikethrough)

            return openingRun.length
        } else {
            return 0
        }
    }
}
