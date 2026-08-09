/// Opening bracket for links (`[`), images (`![`), or links with other markers.
///
/// 移植自 org.commonmark.internal.Bracket
final class Bracket {

    /// The node of a marker such as `!` if present, nil otherwise.
    let markerNode: Text?

    /// The position of the marker if present, nil otherwise.
    let markerPosition: Position?

    /// The node of `[`.
    let bracketNode: Text

    /// The position of `[`.
    let bracketPosition: Position

    /// The position of the content (after the opening bracket)
    let contentPosition: Position

    /// Previous bracket.
    ///
    /// 注意(Swift ARC 差异):Java 为 final;此处需可变以便解析结束时迭代断链,
    /// 避免超长链的级联 deinit 递归导致栈溢出(见 InlineParserImpl.tearDownBracketStack)。
    var previous: Bracket?

    /// Previous delimiter (emphasis, etc) before this bracket.
    let previousDelimiter: Delimiter?

    /// Whether this bracket is allowed to form a link/image (also known as "active").
    var allowed = true

    /// Whether there is an unescaped bracket (opening or closing) after this opening bracket in
    /// the text parsed so far.
    var bracketAfter = false

    /// How deeply nested the most deeply nested node in the content of this bracket is, updated
    /// as nodes are added. Used to limit nesting when this bracket forms a link/image, without
    /// having to look at the content nodes (of which there can be many).
    var contentNestingDepth = 0

    static func link(
        _ bracketNode: Text,
        _ bracketPosition: Position,
        _ contentPosition: Position,
        _ previous: Bracket?,
        _ previousDelimiter: Delimiter?
    ) -> Bracket {
        Bracket(nil, nil, bracketNode, bracketPosition, contentPosition, previous, previousDelimiter)
    }

    static func withMarker(
        _ markerNode: Text?,
        _ markerPosition: Position?,
        _ bracketNode: Text,
        _ bracketPosition: Position,
        _ contentPosition: Position,
        _ previous: Bracket?,
        _ previousDelimiter: Delimiter?
    ) -> Bracket {
        Bracket(
            markerNode, markerPosition, bracketNode, bracketPosition, contentPosition, previous,
            previousDelimiter)
    }

    private init(
        _ markerNode: Text?,
        _ markerPosition: Position?,
        _ bracketNode: Text,
        _ bracketPosition: Position,
        _ contentPosition: Position,
        _ previous: Bracket?,
        _ previousDelimiter: Delimiter?
    ) {
        self.markerNode = markerNode
        self.markerPosition = markerPosition
        self.bracketNode = bracketNode
        self.bracketPosition = bracketPosition
        self.contentPosition = contentPosition
        self.previous = previous
        self.previousDelimiter = previousDelimiter
    }
}
