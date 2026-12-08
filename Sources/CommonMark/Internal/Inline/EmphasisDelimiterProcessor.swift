/// 移植自 org.commonmark.internal.inline.EmphasisDelimiterProcessor
class EmphasisDelimiterProcessor: DelimiterProcessor {

    private let delimiterChar: Character

    init(_ delimiterChar: Character) {
        self.delimiterChar = delimiterChar
    }

    var openingCharacter: Character { delimiterChar }

    var closingCharacter: Character { delimiterChar }

    var minLength: Int { 1 }

    func process(_ openingRun: DelimiterRun, _ closingRun: DelimiterRun) -> Int {
        // "multiple of 3" rule for internal delimiter runs
        if (openingRun.canClose || closingRun.canOpen)
            && closingRun.originalLength % 3 != 0
            && (openingRun.originalLength + closingRun.originalLength) % 3 == 0
        {
            return 0
        }

        let usedDelimiters: Int
        let emphasis: Node
        // calculate actual number of delimiters used from this closer
        if openingRun.length >= 2 && closingRun.length >= 2 {
            usedDelimiters = 2
            emphasis = StrongEmphasis(String([delimiterChar, delimiterChar]))
        } else {
            usedDelimiters = 1
            emphasis = Emphasis(String(delimiterChar))
        }

        let sourceSpans = SourceSpans()
        sourceSpans.append(contentsOf: openingRun.getOpeners(usedDelimiters))

        let opener = openingRun.opener
        for node in Nodes.between(opener, closingRun.closer) {
            emphasis.appendChild(node)
            sourceSpans.append(contentsOf: node.sourceSpans)
        }

        sourceSpans.append(contentsOf: closingRun.getClosers(usedDelimiters))

        emphasis.sourceSpans = sourceSpans.sourceSpans
        opener.insertAfter(emphasis)

        return usedDelimiters
    }
}
