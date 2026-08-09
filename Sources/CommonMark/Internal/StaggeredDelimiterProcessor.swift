/// An implementation of DelimiterProcessor that dispatches all calls to two or more other
/// DelimiterProcessors depending on the length of the delimiter run. All child DelimiterProcessors
/// must have different minimum lengths. A given delimiter run is dispatched to the child with the
/// largest acceptable minimum length. If no child is applicable, the one with the largest minimum
/// length is chosen.
///
/// 移植自 org.commonmark.internal.StaggeredDelimiterProcessor
final class StaggeredDelimiterProcessor: DelimiterProcessor {

    private let delim: Character
    private var minLengthValue = 0
    private var processors: [any DelimiterProcessor] = []  // in descending minLength order

    init(_ delim: Character) {
        self.delim = delim
    }

    var openingCharacter: Character { delim }

    var closingCharacter: Character { delim }

    var minLength: Int { minLengthValue }

    func add(_ dp: any DelimiterProcessor) {
        let len = dp.minLength
        var added = false
        for (index, p) in processors.enumerated() {
            let pLen = p.minLength
            if len > pLen {
                processors.insert(dp, at: index)
                added = true
                break
            } else if len == pLen {
                preconditionFailure(
                    "Cannot add two delimiter processors for char '\(delim)' and minimum length \(len); conflicting processors: \(p), \(dp)"
                )
            }
        }
        if !added {
            processors.append(dp)
            minLengthValue = len
        }
    }

    private func findProcessor(_ len: Int) -> any DelimiterProcessor {
        for p in processors {
            if p.minLength <= len {
                return p
            }
        }
        return processors[0]
    }

    func process(_ openingRun: DelimiterRun, _ closingRun: DelimiterRun) -> Int {
        findProcessor(openingRun.length).process(openingRun, closingRun)
    }
}
