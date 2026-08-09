/// Position within a `Scanner`. This is intentionally kept opaque so as not to expose the
/// internal structure of the Scanner.
///
/// 移植自 org.commonmark.parser.beta.Position
public struct Position: Equatable, Hashable, Comparable {

    let lineIndex: Int
    let index: Int

    init(lineIndex: Int, index: Int) {
        self.lineIndex = lineIndex
        self.index = index
    }

    public static func < (lhs: Position, rhs: Position) -> Bool {
        if lhs.lineIndex != rhs.lineIndex {
            return lhs.lineIndex < rhs.lineIndex
        }
        return lhs.index < rhs.index
    }
}
