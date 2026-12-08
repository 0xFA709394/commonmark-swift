/// 移植自 org.commonmark.internal.InlineParserImpl(行内解析核心)
///
/// 映射说明:
/// - `BitSet` → `Set<Character>`
/// - `IdentityHashMap<Node, Integer>` → `[ObjectIdentifier: Int]`
/// - Java `null` 返回 → Swift Optional
final class InlineParserImpl: InlineParser, InlineParserState {

    private let context: InlineParserContext
    private let inlineContentParserFactories: [any InlineContentParserFactory]
    private let delimiterProcessors: [Character: any DelimiterProcessor]
    private let linkProcessors: [any LinkProcessor]
    private let specialCharacters: Set<Character>
    private let linkMarkers: Set<Character>
    private let maxInlineNesting: Int

    /// Whether `maxInlineNesting` is in effect, i.e. whether nesting depth is tracked.
    private let limitInlineNesting: Bool

    // How deeply nested each inline node we created is, keyed by node identity. A node's depth is
    // one more than the deepest recorded depth among the nodes it wraps, so it accounts for its
    // whole subtree without having to walk it. Both emphasis-like delimiters and links/images
    // record here and read from here, so neither can be used to hide depth from the other.
    // Only maintained when limitInlineNesting is set.
    private var nestingDepths: [ObjectIdentifier: Int] = [:]

    private var inlineParsers: [Character: [any InlineContentParser]] = [:]
    private var inputScanner: Scanner!
    private var includeSourceSpans = false
    private var trailingSpaces = 0

    /// Top delimiter (emphasis, strong emphasis or custom emphasis). (Brackets are on a separate
    /// stack, different from the algorithm described in the spec.)
    private var lastDelimiter: Delimiter?

    /// Top opening bracket (`[` or `![`).
    private var lastBracket: Bracket?

    init(_ context: InlineParserContext) {
        self.context = context
        self.inlineContentParserFactories = InlineParserImpl.calculateInlineContentParserFactories(
            context.customInlineContentParserFactories)
        self.delimiterProcessors = InlineParserImpl.calculateDelimiterProcessors(
            context.customDelimiterProcessors)
        self.linkProcessors = InlineParserImpl.calculateLinkProcessors(context.customLinkProcessors)
        self.linkMarkers = InlineParserImpl.calculateLinkMarkers(context.customLinkMarkers)
        self.maxInlineNesting = context.maxInlineNesting
        self.limitInlineNesting = maxInlineNesting != Int.max
        self.specialCharacters = InlineParserImpl.calculateSpecialCharacters(
            linkMarkers,
            Set(delimiterProcessors.keys),
            inlineContentParserFactories)
    }

    private static func calculateInlineContentParserFactories(
        _ customFactories: [any InlineContentParserFactory]
    ) -> [any InlineContentParserFactory] {
        // Custom parsers can override built-in parsers if they want, so make sure they are tried
        // first
        var list = customFactories
        list.append(BackslashInlineParser.Factory())
        list.append(BackticksInlineParser.Factory())
        list.append(EntityInlineParser.Factory())
        list.append(AutolinkInlineParser.Factory())
        list.append(HtmlInlineParser.Factory())
        return list
    }

    private static func calculateLinkProcessors(_ linkProcessors: [any LinkProcessor]) -> [any LinkProcessor] {
        // Custom link processors can override the built-in behavior, so make sure they are tried
        // first
        var list = linkProcessors
        list.append(CoreLinkProcessor())
        return list
    }

    private static func calculateDelimiterProcessors(
        _ delimiterProcessors: [any DelimiterProcessor]
    ) -> [Character: any DelimiterProcessor] {
        var map: [Character: any DelimiterProcessor] = [:]
        addDelimiterProcessors([AsteriskDelimiterProcessor(), UnderscoreDelimiterProcessor()], &map)
        addDelimiterProcessors(delimiterProcessors, &map)
        return map
    }

    private static func addDelimiterProcessors(
        _ delimiterProcessors: [any DelimiterProcessor],
        _ map: inout [Character: any DelimiterProcessor]
    ) {
        for delimiterProcessor in delimiterProcessors {
            let opening = delimiterProcessor.openingCharacter
            let closing = delimiterProcessor.closingCharacter
            if opening == closing {
                if let old = map[opening], old.openingCharacter == old.closingCharacter {
                    let s: StaggeredDelimiterProcessor
                    if let staggered = old as? StaggeredDelimiterProcessor {
                        s = staggered
                    } else {
                        s = StaggeredDelimiterProcessor(opening)
                        s.add(old)
                    }
                    s.add(delimiterProcessor)
                    map[opening] = s
                } else {
                    addDelimiterProcessorForChar(opening, delimiterProcessor, &map)
                }
            } else {
                addDelimiterProcessorForChar(opening, delimiterProcessor, &map)
                addDelimiterProcessorForChar(closing, delimiterProcessor, &map)
            }
        }
    }

    private static func addDelimiterProcessorForChar(
        _ delimiterChar: Character,
        _ toAdd: any DelimiterProcessor,
        _ delimiterProcessors: inout [Character: any DelimiterProcessor]
    ) {
        if delimiterProcessors[delimiterChar] != nil {
            preconditionFailure("Delimiter processor conflict with delimiter char '\(delimiterChar)'")
        }
        delimiterProcessors[delimiterChar] = toAdd
    }

    private static func calculateLinkMarkers(_ linkMarkers: Set<Character>) -> Set<Character> {
        var set = linkMarkers
        set.insert("!")
        return set
    }

    private static func calculateSpecialCharacters(
        _ linkMarkers: Set<Character>,
        _ delimiterCharacters: Set<Character>,
        _ inlineContentParserFactories: [any InlineContentParserFactory]
    ) -> Set<Character> {
        var set = linkMarkers
        set.formUnion(delimiterCharacters)
        for factory in inlineContentParserFactories {
            set.formUnion(factory.triggerCharacters)
        }
        set.insert("[")
        set.insert("]")
        set.insert("!")
        set.insert("\n")
        return set
    }

    private func createInlineContentParsers() -> [Character: [any InlineContentParser]] {
        var map: [Character: [any InlineContentParser]] = [:]
        for factory in inlineContentParserFactories {
            let parser = factory.create()
            for c in factory.triggerCharacters {
                map[c, default: []].append(parser)
            }
        }
        return map
    }

    // MARK: - InlineParserState

    func scanner() -> Scanner {
        inputScanner
    }

    // MARK: - InlineParser

    /// Parse content in block into inline children, appending them to the block node.
    func parse(_ lines: SourceLines, _ block: Node) {
        reset(lines)

        while true {
            guard let nodes = parseInline() else {
                break
            }
            for node in nodes {
                block.appendChild(node)
            }
        }

        processDelimiters(nil)
        mergeChildTextNodes(block)
        tearDownBracketStack()
    }

    func reset(_ lines: SourceLines) {
        inputScanner = Scanner(lines: lines)
        includeSourceSpans = !lines.sourceSpans.isEmpty
        trailingSpaces = 0
        lastDelimiter = nil
        tearDownBracketStack()
        nestingDepths.removeAll()
        inlineParsers = createInlineContentParsers()
    }

    private func text(_ sourceLines: SourceLines) -> Text {
        let text = Text(sourceLines.content)
        text.sourceSpans = sourceLines.sourceSpans
        return text
    }

    /// Parse the next inline element in subject, advancing our position. On success, return the
    /// new inline node. On failure, return nil.
    private func parseInline() -> [Node]? {
        let c = inputScanner.peek()

        switch c {
        case "[":
            return [parseOpenBracket()]
        case "]":
            return [parseCloseBracket()]
        case "\n":
            return [parseLineBreak()]
        case Scanner.end:
            return nil
        default:
            break
        }

        if linkMarkers.contains(c) {
            let markerPosition = inputScanner.currentPosition
            if let nodes = parseLinkMarker() {
                return nodes
            }
            // Reset and try other things (e.g. inline parsers below)
            inputScanner.currentPosition = markerPosition
        }

        // No inline parser, delimiter or other special handling.
        if !specialCharacters.contains(c) {
            return [parseText()]
        }

        if let inlineParsers = inlineParsers[c] {
            let position = inputScanner.currentPosition
            for inlineParser in inlineParsers {
                if let parsedInline = inlineParser.parse(self) {
                    let node = parsedInline.node
                    inputScanner.currentPosition = parsedInline.position
                    if includeSourceSpans && node.sourceSpans.isEmpty {
                        node.sourceSpans =
                            inputScanner.source(from: position, to: inputScanner.currentPosition).sourceSpans
                    }
                    return [node]
                } else {
                    // Reset position
                    inputScanner.currentPosition = position
                }
            }
        }

        if let delimiterProcessor = delimiterProcessors[c] {
            if let nodes = parseDelimiters(delimiterProcessor, c) {
                return nodes
            }
        }

        // If we get here, even for a special/delimiter character, we will just treat it as text.
        return [parseText()]
    }

    /// Attempt to parse delimiters like emphasis, strong emphasis or custom delimiters.
    private func parseDelimiters(
        _ delimiterProcessor: any DelimiterProcessor, _ delimiterChar: Character
    ) -> [Node]? {
        guard let res = scanDelimiters(delimiterProcessor, delimiterChar) else {
            return nil
        }

        let characters = res.characters

        // Add entry to stack for this opener
        lastDelimiter = Delimiter(characters, delimiterChar, res.canOpen, res.canClose, lastDelimiter)
        if let previous = lastDelimiter!.previous {
            previous.next = lastDelimiter
        }

        return characters
    }

    /// Add open bracket to delimiter stack and add a text node to block's children.
    private func parseOpenBracket() -> Node {
        let start = inputScanner.currentPosition
        inputScanner.next()
        let contentPosition = inputScanner.currentPosition

        let node = text(inputScanner.source(from: start, to: contentPosition))

        // Add entry to stack for this opener
        addBracket(Bracket.link(node, start, contentPosition, lastBracket, lastDelimiter))

        return node
    }

    /// If next character is `[`, add a bracket to the stack. Otherwise, return nil.
    private func parseLinkMarker() -> [Node]? {
        let markerPosition = inputScanner.currentPosition
        inputScanner.next()
        let bracketPosition = inputScanner.currentPosition
        if inputScanner.next("[") {
            let contentPosition = inputScanner.currentPosition
            let bangNode = text(inputScanner.source(from: markerPosition, to: bracketPosition))
            let bracketNode = text(inputScanner.source(from: bracketPosition, to: contentPosition))

            // Add entry to stack for this opener
            addBracket(
                Bracket.withMarker(
                    bangNode,
                    markerPosition,
                    bracketNode,
                    bracketPosition,
                    contentPosition,
                    lastBracket,
                    lastDelimiter))
            return [bangNode, bracketNode]
        } else {
            return nil
        }
    }

    /// Try to match close bracket against an opening in the delimiter stack. Return either a link
    /// or image, or a plain [ character. If there is a matching delimiter, remove it from the
    /// delimiter stack.
    private func parseCloseBracket() -> Node {
        let beforeClose = inputScanner.currentPosition
        inputScanner.next()
        let afterClose = inputScanner.currentPosition

        // Get previous `[` or `![`
        guard let opener = lastBracket else {
            // No matching opener, just return a literal.
            return text(inputScanner.source(from: beforeClose, to: afterClose))
        }

        if !opener.allowed {
            // Matching opener, but it's not allowed, just return a literal.
            removeLastBracket()
            return text(inputScanner.source(from: beforeClose, to: afterClose))
        }

        if let linkOrImage = parseLinkOrImage(opener, beforeClose) {
            return linkOrImage
        }
        inputScanner.currentPosition = afterClose

        // Nothing parsed, just parse the bracket as text and continue
        removeLastBracket()
        return text(inputScanner.source(from: beforeClose, to: afterClose))
    }

    private func parseLinkOrImage(_ opener: Bracket, _ beforeClose: Position) -> Node? {
        guard let linkInfo = parseLinkInfo(opener, beforeClose) else {
            return nil
        }
        let processorStartPosition = inputScanner.currentPosition

        for linkProcessor in linkProcessors {
            guard let linkResult = linkProcessor.process(linkInfo, inputScanner, context)
            else {
                // Reset position in case the processor used the scanner, and it didn't work out.
                inputScanner.currentPosition = processorStartPosition
                continue
            }

            let node = linkResult.node
            let position = linkResult.position
            let includeMarker = linkResult.isIncludeMarker

            switch linkResult.type {
            case .wrap:
                inputScanner.currentPosition = position
                return wrapBracket(opener, node, includeMarker)
            case .replace:
                inputScanner.currentPosition = position
                return replaceBracket(opener, node, includeMarker)
            }
        }

        return nil
    }

    private func parseLinkInfo(_ opener: Bracket, _ beforeClose: Position) -> LinkInfo? {
        // Check to see if we have a link (or image, with a ! in front). The different types:
        // - Inline:       `[foo](/uri)` or with optional title `[foo](/uri "title")`
        // - Reference links
        //   - Full:      `[foo][bar]` (foo is the text and bar is the label that needs to match a
        //     reference)
        //   - Collapsed: `[foo][]`    (foo is both the text and label)
        //   - Shortcut:  `[foo]`      (foo is both the text and label)

        // Starting position is after the closing `]`
        let afterClose = inputScanner.currentPosition

        // Maybe an inline link/image
        if let destinationTitle = InlineParserImpl.parseInlineDestinationTitle(inputScanner) {
            let text = inputScanner.source(from: opener.contentPosition, to: beforeClose).content
            return LinkInfoImpl(
                opener.markerNode,
                opener.bracketNode,
                text,
                nil,
                destinationTitle.destination,
                destinationTitle.title,
                afterClose)
        }
        // Not an inline link/image, rewind back to after `]`.
        inputScanner.currentPosition = afterClose

        // Maybe a reference link/image like `[foo][bar]`, `[foo][]` or `[foo]`.
        // Note that even `[foo](` could be a valid link if foo is a reference, which is why we
        // try this even if the `(` failed to be parsed as an inline link/image before.

        // See if there's a link label like `[bar]` or `[]`
        let label = InlineParserImpl.parseLinkLabel(inputScanner)
        if label == nil {
            // No label, rewind back
            inputScanner.currentPosition = afterClose
        }
        let textIsReference = label == nil || label!.isEmpty
        if opener.bracketAfter && textIsReference && opener.markerNode == nil {
            // In case of shortcut or collapsed links, the text is used as the reference. But the
            // reference is not allowed to contain an unescaped bracket, so if that's the case we
            // don't need to continue. This is an optimization.
            return nil
        }

        let text = inputScanner.source(from: opener.contentPosition, to: beforeClose).content
        return LinkInfoImpl(
            opener.markerNode, opener.bracketNode, text, label, nil, nil, afterClose)
    }

    private func wrapBracket(_ opener: Bracket, _ wrapperNode: Node, _ includeMarker: Bool) -> Node? {
        // Wrapping this content would nest it one level deeper. Images can contain images, so
        // without a limit input like "![".repeat(n) + "x" + "](u)".repeat(n) nests arbitrarily
        // deep, same as for delimiters. Bail out before changing anything; the caller then treats
        // the brackets as plain text.
        //
        // Note that this can under-count by whatever nesting the processDelimiters call below adds
        // to the content afterwards (e.g. "[*a*](u)" with a limit of 1 still wraps, resulting in
        // depth 2). That's bounded: the depth recorded at the end of this method is exact by then,
        // so anything wrapping the result sees the true depth, and the tree can exceed the limit
        // by at most one level.
        if limitInlineNesting && opener.contentNestingDepth >= maxInlineNesting {
            return nil
        }

        // Add all nodes between the opening bracket and now (closing bracket) as child nodes of
        // the link
        var n = opener.bracketNode.next
        while let node = n {
            let next = node.next
            wrapperNode.appendChild(node)
            n = next
        }

        if includeSourceSpans {
            let startPosition =
                includeMarker && opener.markerPosition != nil
                ? opener.markerPosition!
                : opener.bracketPosition
            wrapperNode.sourceSpans =
                inputScanner.source(from: startPosition, to: inputScanner.currentPosition).sourceSpans
        }

        // Process delimiters such as emphasis inside link/image
        processDelimiters(opener.previousDelimiter)
        mergeChildTextNodes(wrapperNode)
        // We don't need the corresponding text node anymore, we turned it into a link/image node
        if includeMarker && opener.markerNode != nil {
            opener.markerNode!.unlink()
        }
        opener.bracketNode.unlink()
        removeLastBracket()

        // Record the depth after removing the bracket, so that it counts towards the content of
        // the enclosing bracket (if any) instead of this one. Note that processDelimiters above
        // may have nested the content further, which contentNestingDepth includes by now.
        recordNestingDepth(wrapperNode, opener.contentNestingDepth + 1)

        // Links within links are not allowed. We found this link, so there can be no other links
        // around it.
        if opener.markerNode == nil {
            disallowPreviousLinks()
        }

        return wrapperNode
    }

    private func replaceBracket(_ opener: Bracket, _ node: Node, _ includeMarker: Bool) -> Node {
        // Remove delimiters (but keep text nodes)
        while lastDelimiter != nil && lastDelimiter !== opener.previousDelimiter {
            removeDelimiterKeepNode(lastDelimiter!)
        }

        if includeSourceSpans {
            let startPosition =
                includeMarker && opener.markerPosition != nil
                ? opener.markerPosition!
                : opener.bracketPosition
            node.sourceSpans =
                inputScanner.source(from: startPosition, to: inputScanner.currentPosition).sourceSpans
        }

        removeLastBracket()

        // Remove nodes that we added since the opener, because we're replacing them
        var n: Node? =
            includeMarker && opener.markerNode != nil ? opener.markerNode : opener.bracketNode
        while let current = n {
            let next = current.next
            current.unlink()
            n = next
        }

        // Record the depth after removing the bracket, so that it counts towards the content of
        // the enclosing bracket (if any) instead of this one. The replacement node typically has
        // no children (e.g. a footnote reference), but a LinkProcessor is free to attach some, so
        // measure them.
        recordNestingDepth(node, nestingDepthOfSiblings(node.firstChild, nil) + 1)

        // Links within links are not allowed. We found this link, so there can be no other links
        // around it. Note that this makes any syntax like `[foo]` behave the same as built-in
        // links, which is probably a good default (it works for footnotes). It might be useful
        // for a `LinkProcessor` to be able to specify the behavior; something we could add to
        // `LinkResult` in the future if requested.
        if opener.markerNode == nil || !includeMarker {
            disallowPreviousLinks()
        }

        return node
    }

    private func addBracket(_ bracket: Bracket) {
        if let last = lastBracket {
            last.bracketAfter = true
        }
        lastBracket = bracket
    }

    private func removeLastBracket() {
        let bracket = lastBracket!
        lastBracket = bracket.previous
        // Whatever was nested inside this bracket is now content of the enclosing bracket, either
        // as the child nodes of the link/image this bracket formed, or (if it didn't form one) as
        // the nodes that were between the brackets.
        if let last = lastBracket, bracket.contentNestingDepth > last.contentNestingDepth {
            last.contentNestingDepth = bracket.contentNestingDepth
        }
    }

    private func disallowPreviousLinks() {
        var bracket = lastBracket
        while let current = bracket {
            if current.markerNode == nil {
                // Disallow link opener. It will still get matched, but will not result in a link.
                current.allowed = false
            }
            bracket = current.previous
        }
    }

    /// Try to parse the destination and an optional title for an inline link/image.
    private static func parseInlineDestinationTitle(_ scanner: Scanner) -> DestinationTitle? {
        if !scanner.next("(") {
            return nil
        }

        scanner.whitespace()
        guard let dest = parseLinkDestination(scanner) else {
            return nil
        }

        var title: String? = nil
        let whitespace = scanner.whitespace()
        // title needs a whitespace before
        if whitespace >= 1 {
            title = parseLinkTitle(scanner)
            scanner.whitespace()
        }
        if !scanner.next(")") {
            // Don't have a closing `)`, so it's not a destination and title.
            // Note that something like `[foo](` could still be valid later, `(` will just be text.
            return nil
        }
        return DestinationTitle(dest, title)
    }

    /// Attempt to parse link destination, returning the string or nil if no match.
    private static func parseLinkDestination(_ scanner: Scanner) -> String? {
        let delimiter = scanner.peek()
        let start = scanner.currentPosition
        if !LinkScanner.scanLinkDestination(scanner) {
            return nil
        }

        let dest: String
        if delimiter == "<" {
            // chop off surrounding <..>:
            let rawDestination = scanner.source(from: start, to: scanner.currentPosition).content
            dest = rawDestination.utf16Substring(from: 1, to: rawDestination.utf16Count - 1)
        } else {
            dest = scanner.source(from: start, to: scanner.currentPosition).content
        }

        return Escaping.unescapeString(dest)
    }

    /// Attempt to parse link title (sans quotes), returning the string or nil if no match.
    private static func parseLinkTitle(_ scanner: Scanner) -> String? {
        let start = scanner.currentPosition
        if !LinkScanner.scanLinkTitle(scanner) {
            return nil
        }

        // chop off ', " or parens
        let rawTitle = scanner.source(from: start, to: scanner.currentPosition).content
        let title = rawTitle.utf16Substring(from: 1, to: rawTitle.utf16Count - 1)
        return Escaping.unescapeString(title)
    }

    /// Attempt to parse a link label, returning the label between the brackets or nil.
    static func parseLinkLabel(_ scanner: Scanner) -> String? {
        if !scanner.next("[") {
            return nil
        }

        let start = scanner.currentPosition
        if !LinkScanner.scanLinkLabelContent(scanner) {
            return nil
        }
        let end = scanner.currentPosition

        if !scanner.next("]") {
            return nil
        }

        let content = scanner.source(from: start, to: end).content
        // spec: A link label can have at most 999 characters inside the square brackets.
        if content.utf16Count > 999 {
            return nil
        }

        return content
    }

    private func parseLineBreak() -> Node {
        inputScanner.next()

        let hard = trailingSpaces >= 2
        trailingSpaces = 0
        if hard {
            return HardLineBreak()
        } else {
            return SoftLineBreak()
        }
    }

    /// Parse the next character as plain text, and possibly more if the following characters are
    /// non-special.
    private func parseText() -> Node {
        let start = inputScanner.currentPosition
        inputScanner.next()
        var c: Character = "\0"
        while true {
            c = inputScanner.peek()
            if c == Scanner.end || specialCharacters.contains(c) {
                break
            }
            inputScanner.next()
        }

        let source = inputScanner.source(from: start, to: inputScanner.currentPosition)
        var content = source.content

        if c == "\n" {
            // We parsed until the end of the line. Trim any trailing spaces and remember them
            // (for hard line breaks).
            let end = content.skipBackwards(" ", from: content.utf16Count - 1, to: 0) + 1
            trailingSpaces = content.utf16Count - end
            content = content.utf16Substring(from: 0, to: end)
        } else if c == Scanner.end {
            // For the last line, both tabs and spaces are trimmed for some reason (checked with
            // commonmark.js).
            let end = content.skipSpaceTabBackwards(from: content.utf16Count - 1, to: 0) + 1
            content = content.utf16Substring(from: 0, to: end)
        }

        let text = Text(content)
        text.sourceSpans = source.sourceSpans
        return text
    }

    /// Scan a sequence of characters with code delimiterChar, and return information about the
    /// number of delimiters and whether they are positioned such that they can open and/or close
    /// emphasis or strong emphasis.
    ///
    /// - Returns: information about delimiter run, or nil
    private func scanDelimiters(
        _ delimiterProcessor: any DelimiterProcessor, _ delimiterChar: Character
    ) -> DelimiterData? {
        let before = inputScanner.peekPreviousCodePoint()
        let start = inputScanner.currentPosition

        // Quick check to see if we have enough delimiters.
        let delimiterCount = inputScanner.matchMultiple(delimiterChar)
        if delimiterCount < delimiterProcessor.minLength {
            inputScanner.currentPosition = start
            return nil
        }

        // We do have enough, extract a text node for each delimiter character.
        var delimiters: [Text] = []
        inputScanner.currentPosition = start
        var positionBefore = start
        while inputScanner.next(delimiterChar) {
            delimiters.append(text(inputScanner.source(from: positionBefore, to: inputScanner.currentPosition)))
            positionBefore = inputScanner.currentPosition
        }

        let after = inputScanner.peekCodePoint()

        // We could be more lazy here, in most cases we don't need to do every match case.
        let beforeIsPunctuation =
            before == Scanner.end || Characters.isPunctuationCodePoint(before)
        let beforeIsWhitespace =
            before == Scanner.end || Characters.isWhitespaceCodePoint(before)
        let afterIsPunctuation =
            after == Scanner.end || Characters.isPunctuationCodePoint(after)
        let afterIsWhitespace = after == Scanner.end || Characters.isWhitespaceCodePoint(after)

        let leftFlanking =
            !afterIsWhitespace
            && (!afterIsPunctuation || beforeIsWhitespace || beforeIsPunctuation)
        let rightFlanking =
            !beforeIsWhitespace
            && (!beforeIsPunctuation || afterIsWhitespace || afterIsPunctuation)
        let canOpen: Bool
        let canClose: Bool
        if delimiterChar == "_" {
            canOpen = leftFlanking && (!rightFlanking || beforeIsPunctuation)
            canClose = rightFlanking && (!leftFlanking || afterIsPunctuation)
        } else {
            canOpen = leftFlanking && delimiterChar == delimiterProcessor.openingCharacter
            canClose = rightFlanking && delimiterChar == delimiterProcessor.closingCharacter
        }

        return DelimiterData(delimiters, canOpen, canClose)
    }

    private func processDelimiters(_ stackBottom: Delimiter?) {
        // Keep track of the bottom of each kind of opener to have a lower bound on search
        var openerBottoms: [DelimiterSearchKey: Delimiter] = [:]

        // Some delimiter processors only consume part of a run per call (e.g. 2 characters for
        // StrongEmphasis), so a run can be matched over and over, each time nesting the node just
        // created one level deeper inside a new one. Input like "*".repeat(n) + "x" +
        // "*".repeat(n) therefore nests as deep as the input is long, which would overflow the
        // stack of any recursive consumer of the tree (e.g. a renderer).
        //
        // To limit that, a match is only allowed if the node it creates would be nested at most
        // maxInlineNesting levels deep, which is one more than the deepest of the nodes it wraps
        // (see nestingDepths). Measuring the content this way rather than tracking the delimiters
        // themselves also covers nesting that builds up without any delimiter being reused, e.g.
        // "*a ".repeat(n) + " b*".repeat(n), where each level uses a different pair of runs.
        //
        // Delimiters that can't be matched are left as plain text by the cleanup at the end of
        // this method.

        // find first closer above stackBottom:
        var closer = lastDelimiter
        while closer != nil && closer!.previous !== stackBottom {
            closer = closer!.previous
        }
        // move forward, looking for closers, and handling each
        while let currentCloser = closer {
            let delimiterProcessor = delimiterProcessors[currentCloser.delimiterChar]
            if !currentCloser.canClose || delimiterProcessor == nil {
                closer = currentCloser.next
                continue
            }

            let searchKey = DelimiterSearchKey(
                currentCloser.delimiterChar,
                // Also distinguish by length of run and whether closer can open.
                currentCloser.originalLength % 3 + (currentCloser.canOpen ? 3 : 0))
            let openerBottom = openerBottoms[searchKey]

            let openingDelimiterChar = delimiterProcessor!.openingCharacter

            // Found delimiter closer. Now look back for first matching opener.
            var usedDelims = 0
            var openerFound = false
            var matchDepth = 0
            var createdNode: Node? = nil
            var opener = currentCloser.previous
            // The depth of the content is monotonically non-decreasing as opener moves further
            // back (the range it would wrap only grows), so instead of rescanning that
            // ever-growing range from scratch for every candidate -- which would make a single
            // closer's search quadratic -- extend a running maximum, scanning each newly-exposed
            // segment once.
            var scanBoundary = currentCloser.closer
            var contentDepth = 0
            while opener != nil && opener !== stackBottom && opener !== openerBottom {
                if limitInlineNesting {
                    contentDepth = max(
                        contentDepth,
                        nestingDepthOfSiblings(opener!.opener.next, scanBoundary))
                    scanBoundary = opener!.opener
                    if contentDepth >= maxInlineNesting {
                        // Because the depth only grows as we move further back, no opener can
                        // match anymore.
                        break
                    }
                }

                if opener!.canOpen && opener!.delimiterChar == openingDelimiterChar {
                    usedDelims = delimiterProcessor!.process(opener!, currentCloser)
                    if usedDelims > 0 {
                        openerFound = true
                        matchDepth = contentDepth + 1
                        // The node process() just created is conventionally inserted right after
                        // the opener's innermost remaining character (all built-in and extension
                        // DelimiterProcessors follow this); grab it now, before the character
                        // removal below unlinks that very character.
                        createdNode = opener!.opener.next
                        break
                    }
                }
                opener = opener!.previous
            }

            if !openerFound {
                // Set lower bound for future searches for openers.
                openerBottoms[searchKey] = currentCloser.previous
                // removeDelimiter 会断开 next/previous 链接(防 ARC 级联 deinit),
                // 必须先取出后继再移除,否则循环会提前退出、漏掉上方所有分隔符。
                let next = currentCloser.next
                if !currentCloser.canOpen {
                    // We can remove a closer that can't be an opener,
                    // once we've seen there's no matching opener:
                    removeDelimiterKeepNode(currentCloser)
                }
                closer = next
                continue
            }

            // Remove number of used delimiters nodes.
            for _ in 0..<usedDelims {
                let delimiter = opener!.characters.removeLast()
                delimiter.unlink()
            }
            for _ in 0..<usedDelims {
                let delimiter = currentCloser.characters.removeFirst()
                delimiter.unlink()
            }

            removeDelimitersBetween(opener!, currentCloser)

            if let created = createdNode {
                recordNestingDepth(created, matchDepth)
            }

            // No delimiter characters left to process, so we can remove delimiter and the now
            // empty node.
            if opener!.length == 0 {
                removeDelimiterAndNodes(opener!)
            }

            if currentCloser.length == 0 {
                let next = currentCloser.next
                removeDelimiterAndNodes(currentCloser)
                closer = next
            }
        }

        // remove all delimiters
        while lastDelimiter != nil && lastDelimiter !== stackBottom {
            removeDelimiterKeepNode(lastDelimiter!)
        }
    }

    /// Remember how deeply nested a node we just created is, so that anything wrapping it later
    /// sees the depth it contributes: an enclosing delimiter pair looks it up via
    /// `nestingDepthOfSiblings` (it needs the depth of a range of nodes), an enclosing bracket via
    /// the running maximum on `Bracket.contentNestingDepth` (it needs the depth of all content
    /// since the bracket was opened, so it can avoid looking at the nodes at all).
    private func recordNestingDepth(_ node: Node, _ depth: Int) {
        if !limitInlineNesting {
            return
        }
        nestingDepths[ObjectIdentifier(node)] = depth
        if let last = lastBracket, depth > last.contentNestingDepth {
            last.contentNestingDepth = depth
        }
    }

    // The deepest recorded nesting depth among the siblings starting at first, up to (excluding)
    // end (or to the last sibling if end is nil). Only these direct siblings are inspected, not
    // their descendants -- each recorded depth already accounts for its own subtree.
    private func nestingDepthOfSiblings(_ first: Node?, _ end: Node?) -> Int {
        var depth = 0
        var node = first
        while node != nil && node !== end {
            if let nodeDepth = nestingDepths[ObjectIdentifier(node!)], nodeDepth > depth {
                depth = nodeDepth
            }
            node = node!.next
        }
        return depth
    }

    private func removeDelimitersBetween(_ opener: Delimiter, _ closer: Delimiter) {
        var delimiter = closer.previous
        while delimiter != nil && delimiter !== opener {
            let previousDelimiter = delimiter!.previous
            removeDelimiterKeepNode(delimiter!)
            delimiter = previousDelimiter
        }
    }

    /// Remove the delimiter and the corresponding text node. For used delimiters, e.g. `*` in
    /// `*foo*`.
    private func removeDelimiterAndNodes(_ delim: Delimiter) {
        removeDelimiter(delim)
    }

    /// Remove the delimiter but keep the corresponding node as text. For unused delimiters such
    /// as `_` in `foo_bar`.
    private func removeDelimiterKeepNode(_ delim: Delimiter) {
        removeDelimiter(delim)
    }

    private func removeDelimiter(_ delim: Delimiter) {
        if let previous = delim.previous {
            previous.next = delim.next
        }
        if let next = delim.next {
            next.previous = delim.previous
        } else {
            // top of stack
            lastDelimiter = delim.previous
        }
        // Swift ARC 差异:断开移出节点的链接,否则整条链成为引用孤岛,
        // 释放时级联 deinit 递归过深会栈溢出(病态输入 10 万级)。
        delim.next = nil
        delim.previous = nil
    }

    /// 迭代拆除 bracket 链(Java 由 GC 处理;Swift ARC 级联 deinit 递归会栈溢出)
    private func tearDownBracketStack() {
        var bracket = lastBracket
        lastBracket = nil
        while let current = bracket {
            let prev = current.previous
            current.previous = nil
            bracket = prev
        }
    }

    private func mergeChildTextNodes(_ node: Node) {
        // No children, no need for merging
        if node.firstChild == nil {
            return
        }

        // Merge adjacent text nodes among the children of `node` and, iteratively, of all its
        // descendants. An explicit stack is used rather than recursion so that deeply nested
        // inline content (e.g. thousands of nested emphasis) cannot overflow the call stack.
        // Each parent's text runs are disjoint from its descendants', so the order in which
        // parents are processed does not affect the result.
        var parents: [Node] = []
        parents.append(node)
        while !parents.isEmpty {
            mergeTextNodesInclusive(parents.removeLast(), &parents)
        }
    }

    private func mergeTextNodesInclusive(_ parent: Node, _ parents: inout [Node]) {
        var first: Text? = nil
        var last: Text? = nil
        var length = 0

        var node = parent.firstChild
        let toNode = parent.lastChild
        while let current = node {
            if let text = current as? Text {
                if first == nil {
                    first = text
                }
                length += text.literal?.utf16Count ?? 0
                last = text
            } else {
                mergeIfNeeded(first, last, length)
                first = nil
                last = nil
                length = 0

                // Defer this child's own children to the outer loop instead of recursing.
                if current.firstChild != nil {
                    parents.append(current)
                }
            }
            if current === toNode {
                break
            }
            node = current.next
        }

        mergeIfNeeded(first, last, length)
    }

    private func mergeIfNeeded(_ first: Text?, _ last: Text?, _ textLength: Int) {
        if let first = first, let last = last, first !== last {
            var sb = ""
            sb.reserveCapacity(textLength)
            sb.append(first.literal ?? "")
            var sourceSpans: SourceSpans? = nil
            if includeSourceSpans {
                sourceSpans = SourceSpans()
                sourceSpans!.append(contentsOf: first.sourceSpans)
            }
            var node = first.next
            let stop = last.next
            while node !== stop {
                sb.append((node as? Text)?.literal ?? "")
                sourceSpans?.append(contentsOf: node!.sourceSpans)

                let unlink = node!
                node = node!.next
                unlink.unlink()
            }
            first.literal = sb
            if let sourceSpans = sourceSpans {
                first.sourceSpans = sourceSpans.sourceSpans
            }
        }
    }

    private struct DelimiterSearchKey: Hashable {
        let delimiterChar: Character
        let caseNumber: Int

        init(_ delimiterChar: Character, _ caseNumber: Int) {
            self.delimiterChar = delimiterChar
            self.caseNumber = caseNumber
        }
    }

    private struct DelimiterData {
        let characters: [Text]
        let canOpen: Bool
        let canClose: Bool

        init(_ characters: [Text], _ canOpen: Bool, _ canClose: Bool) {
            self.characters = characters
            self.canOpen = canOpen
            self.canClose = canClose
        }
    }

    /// A destination and optional title for a link or image.
    private struct DestinationTitle {
        let destination: String
        let title: String?

        init(_ destination: String, _ title: String?) {
            self.destination = destination
            self.title = title
        }
    }

    private struct LinkInfoImpl: LinkInfo {
        let marker: Text?
        let openingBracket: Text
        let text: String
        let label: String?
        let destination: String?
        let title: String?
        let afterTextBracket: Position

        init(
            _ marker: Text?, _ openingBracket: Text, _ text: String, _ label: String?,
            _ destination: String?, _ title: String?, _ afterTextBracket: Position
        ) {
            self.marker = marker
            self.openingBracket = openingBracket
            self.text = text
            self.label = label
            self.destination = destination
            self.title = title
            self.afterTextBracket = afterTextBracket
        }
    }
}
