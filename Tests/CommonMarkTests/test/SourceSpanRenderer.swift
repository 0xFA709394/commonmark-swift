import Foundation
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/SourceSpanRenderer.java(测试辅助)
enum SourceSpanRenderer {

    /// Render source spans in the document using source position's line and column index.
    static func renderWithLineColumn(_ document: Node, _ source: String) -> String {
        let visitor = SourceSpanMarkersVisitor()
        document.accept(visitor)
        let lineColumnMarkers = visitor.lineColumnMarkers

        var sb = ""

        // Java: source.split("\n") — 丢弃尾部空串
        var lines = source.components(separatedBy: "\n")
        while lines.count > 1 && lines.last!.isEmpty {
            lines.removeLast()
        }

        for lineIndex in 0..<lines.count {
            let line = lines[lineIndex]
            let lineMarkers = lineColumnMarkers[lineIndex]
            for i in 0..<line.utf16Count {
                appendMarkers(lineMarkers, i, &sb)
                sb.append(line.charAt(i))
            }
            appendMarkers(lineMarkers, line.utf16Count, &sb)
            sb.append("\n")
        }

        return sb
    }

    /// Render source spans in the document using source position's input index.
    static func renderWithInputIndex(_ document: Node, _ source: String) -> String {
        let visitor = SourceSpanMarkersVisitor()
        document.accept(visitor)
        let markers = visitor.inputIndexMarkers

        var sb = ""
        for i in 0..<source.utf16Count {
            for marker in markers[i] ?? [] {
                sb.append(marker)
            }
            sb.append(source.charAt(i))
        }
        return sb
    }

    private static func appendMarkers(
        _ lineMarkers: [Int: [String]]?, _ columnIndex: Int, _ sb: inout String
    ) {
        if let columnMarkers = lineMarkers?[columnIndex] {
            for marker in columnMarkers {
                sb.append(marker)
            }
        }
    }

    private final class SourceSpanMarkersVisitor: AbstractVisitor {

        private static let opening: [Character] = ["(", "{", "[", "<", "⸢", "⸤"]
        private static let closing: [Character] = [")", "}", "]", ">", "⸣", "⸥"]

        private(set) var lineColumnMarkers: [Int: [Int: [String]]] = [:]
        private(set) var inputIndexMarkers: [Int: [String]] = [:]

        private var markerIndex = 0

        override func visitChildren(_ parent: Node) {
            if !parent.sourceSpans.isEmpty {
                for span in parent.sourceSpans {
                    let opener = String(
                        SourceSpanMarkersVisitor.opening[
                            markerIndex % SourceSpanMarkersVisitor.opening.count])
                    let closer = String(
                        SourceSpanMarkersVisitor.closing[
                            markerIndex % SourceSpanMarkersVisitor.closing.count])

                    let line = span.lineIndex
                    let col = span.columnIndex
                    let input = span.inputIndex
                    let length = span.length

                    addLineMarker(line, col, opener, atFront: false)
                    addLineMarker(line, col + length, closer, atFront: true)

                    inputIndexMarkers[input, default: []].append(opener)
                    inputIndexMarkers[input + length, default: []].insert(closer, at: 0)
                }
                markerIndex += 1
            }
            super.visitChildren(parent)
        }

        private func addLineMarker(_ line: Int, _ col: Int, _ marker: String, atFront: Bool) {
            var colMap = lineColumnMarkers[line] ?? [:]
            var list = colMap[col] ?? []
            if atFront {
                list.insert(marker, at: 0)
            } else {
                list.append(marker)
            }
            colMap[col] = list
            lineColumnMarkers[line] = colMap
        }
    }
}
