#if canImport(UIKit)
import UIKit
#if !COCOAPODS
import CommonMark
import CommonMarkExtGFMStrikethrough
import CommonMarkExtIns
import CommonMarkExtFootnotes
import CommonMarkExtTaskListItems
import CommonMarkExtImageAttributes
#endif

/// 把段落/标题的行内容序列化为 HTML 片段,供 HTMLAttributedStringBuilder 统一渲染。
/// markdown 行内格式映射为对应标签;HtmlInline 原样下发;扩展节点回退纯文本。
enum HtmlInlineSerializer {

    static func serialize(childrenOf parent: Node, footnoteNumbers: [String: Int] = [:]) -> String {
        var result = ""
        var child = parent.firstChild
        while let node = child {
            serialize(node, footnoteNumbers: footnoteNumbers, into: &result)
            child = node.next
        }
        return result
    }

    private static func serialize(_ node: Node, footnoteNumbers: [String: Int], into output: inout String) {
        switch node {
        case let text as Text:
            output += escape(text.literal ?? "")
        case let html as HtmlInline:
            output += html.literal ?? ""
        case let strong as StrongEmphasis:
            wrap("strong", childrenOf: strong, footnoteNumbers: footnoteNumbers, into: &output)
        case let emphasis as Emphasis:
            wrap("em", childrenOf: emphasis, footnoteNumbers: footnoteNumbers, into: &output)
        case let strikethrough as Strikethrough:
            wrap("s", childrenOf: strikethrough, footnoteNumbers: footnoteNumbers, into: &output)
        case let ins as Ins:
            wrap("u", childrenOf: ins, footnoteNumbers: footnoteNumbers, into: &output)
        case let code as Code:
            output += "<code>" + escape(code.literal ?? "") + "</code>"
        case let link as Link:
            if let destination = link.destination,
                let url = AttributedStringRenderer.linkURL(from: destination)
            {
                output += "<a href=\"" + escape(url.absoluteString) + "\">"
                output += serialize(childrenOf: link, footnoteNumbers: footnoteNumbers)
                output += "</a>"
            } else {
                output += serialize(childrenOf: link, footnoteNumbers: footnoteNumbers)
            }
        case let image as Image:
            let model = AttributedStringRenderer.imageModel(for: image)
            if let url = model.url {
                // 混排段落图片保留为 <img>(走 HTML 附件管线:占位 + 远程加载)
                var tag = "<img src=\"" + escape(url.absoluteString) + "\""
                if let width = model.width { tag += " width=\"\(width.intValue)\"" }
                if let height = model.height { tag += " height=\"\(height.intValue)\"" }
                tag += ">"
                output += tag
            } else {
                output += serialize(childrenOf: image, footnoteNumbers: footnoteNumbers) // 无 URL 退化 alt 文本
            }
        case is SoftLineBreak, is HardLineBreak:
            output += "<br/>"
        case let marker as TaskListItemMarker:
            output += marker.checked ? "☑ " : "☐ " // HTML 路径下 visit(customNode:) 不会执行,在此补勾选框
        case is ImageAttributes:
            break // 图片属性不做视觉处理
        case let reference as FootnoteReference:
            if let number = footnoteNumbers[reference.label] {
                output += "<sup>[^\(number)]</sup>" // 上标小号,对齐纯路径样式
            } else {
                output += escape("[^\(reference.label)]")
            }
        default:
            output += serialize(childrenOf: node, footnoteNumbers: footnoteNumbers)
        }
    }

    private static func wrap(
        _ tag: String, childrenOf node: Node, footnoteNumbers: [String: Int], into output: inout String
    ) {
        output += "<" + tag + ">"
        output += serialize(childrenOf: node, footnoteNumbers: footnoteNumbers)
        output += "</" + tag + ">"
    }

    static func escape(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
#endif
