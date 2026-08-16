#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.ins.internal.InsDelimiterProcessor
final class InsDelimiterProcessor: DelimiterProcessor {

    var openingCharacter: Character { "+" }

    var closingCharacter: Character { "+" }

    var minLength: Int { 2 }

    func process(_ openingRun: DelimiterRun, _ closingRun: DelimiterRun) -> Int {
        if openingRun.length >= 2 && closingRun.length >= 2 {
            // Use exactly two delimiters even if we have more, and don't care about internal
            // openers/closers.

            let opener = openingRun.opener

            // Wrap nodes between delimiters in ins.
            let ins = Ins()

            let sourceSpans = SourceSpans.empty()
            sourceSpans.addAllFrom(openingRun.getOpeners(2))

            for node in Nodes.between(opener, closingRun.closer) {
                ins.appendChild(node)
                sourceSpans.addAll(node.sourceSpans)
            }

            sourceSpans.addAllFrom(closingRun.getClosers(2))
            ins.setSourceSpans(sourceSpans.getSourceSpans())

            opener.insertAfter(ins)

            return 2
        } else {
            return 0
        }
    }
}
