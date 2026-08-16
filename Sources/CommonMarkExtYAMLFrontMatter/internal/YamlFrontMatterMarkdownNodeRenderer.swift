#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.front.matter.internal.YamlFrontMatterMarkdownNodeRenderer
final class YamlFrontMatterMarkdownNodeRenderer: YamlFrontMatterNodeRenderer {
    private let writer: MarkdownWriter

    init(_ context: any MarkdownNodeRendererContext) {
        self.writer = context.writer
    }

    override func render(_ node: Node) {
        renderBoundary()
        var child = node.firstChild
        while let current = child {
            if let frontMatterNode = current as? YamlFrontMatterNode {
                renderNode(frontMatterNode)
            } else if let rawContent = current as? YamlFrontMatterRawContent {
                renderContent(rawContent)
            }
            child = current.next
        }
        renderBoundary()
        writer.line()
    }

    private func renderBoundary() {
        writer.raw("---")
        writer.line()
    }

    private func renderNode(_ node: YamlFrontMatterNode) {
        let values = node.values
        if values.isEmpty {
            renderEmptyValue(node.key)
        } else if values.count == 1 {
            let value = values[0]
            if value.contains("\n") {
                renderMultiLineValue(node.key, value.components(separatedBy: "\n"))
            } else {
                renderSingleValue(node.key, value)
            }
        } else {
            renderListValue(node.key, values)
        }
    }

    private func renderEmptyValue(_ key: String) {
        writer.raw(key + ":")
        writer.line()
    }

    private func renderSingleValue(_ key: String, _ value: String) {
        writer.raw(key + ": " + escapeValue(value))
        writer.line()
    }

    private func renderMultiLineValue(_ key: String, _ lines: [String]) {
        writer.raw(key + ": |")
        writer.line()
        for line in lines {
            writer.raw("  " + line)
            writer.line()
        }
    }

    private func renderListValue(_ key: String, _ values: [String]) {
        writer.raw(key + ":")
        writer.line()
        for value in values {
            writer.raw("  - " + escapeValue(value))
            writer.line()
        }
    }

    private func escapeValue(_ value: String) -> String {
        if needsQuoting(value) {
            return "'" + value.replacingOccurrences(of: "'", with: "''") + "'"
        }
        return value
    }

    private func needsQuoting(_ value: String) -> Bool {
        // NOTE: Deliberately not escaping values which are balanced flow-style arrays/mappings.
        // This preserves the round-trip behaviour where these are parsed as a plain string -
        // outputting them as-is will result in a valid flow-style array/mapping in the output.
        if isFlowCollection(value) {
            return false
        }

        return value.isEmpty
            // Key/value separator
            || value.contains(": ")
            // Comment indicator
            || value.contains(" #")
            // List indicator
            || value.hasPrefix("-")
            || value.contains("'")
            || value.contains("\"")
            // Unbalanced flow-style list
            || value.hasPrefix("[")
            // Unbalanced flow-style mapping
            || value.hasPrefix("{")
    }

    private func isFlowCollection(_ value: String) -> Bool {
        (value.hasPrefix("[") && value.hasSuffix("]"))
            || (value.hasPrefix("{") && value.hasSuffix("}"))
    }

    private func renderContent(_ content: YamlFrontMatterRawContent) {
        let body = content.content
        writer.raw(body)
        if !body.hasSuffix("\n") {
            writer.raw("\n")
        }
    }
}
