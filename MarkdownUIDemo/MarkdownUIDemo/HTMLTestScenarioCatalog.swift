import UIKit
import CommonMark

struct HTMLTestScenario {
    let id: String
    let category: String
    let title: String
    let html: String
    let expectedText: [String]
}

enum HTMLTestScenarioCatalog {
    static let all: [HTMLTestScenario] = inlineScenarios()
        + headingScenarios()
        + listScenarios()
        + tableScenarios()
        + linkAndMediaScenarios()
        + formScenarios()
        + styleScenarios()
        + entityScenarios()
        + semanticScenarios()
        + recoveryAndMixedScenarios()

    private static func make(
        _ prefix: String, _ category: String, _ index: Int, _ title: String,
        _ html: String, _ expectedText: [String]
    ) -> HTMLTestScenario {
        HTMLTestScenario(
            id: String(format: "%@-%03d", prefix, index), category: category,
            title: title, html: html, expectedText: expectedText)
    }

    private static func inlineScenarios() -> [HTMLTestScenario] {
        let tags: [(String, String)] = [
            ("b", ""), ("strong", ""), ("i", ""), ("em", ""), ("u", ""),
            ("s", ""), ("strike", ""), ("del", ""), ("ins", ""), ("mark", ""),
            ("small", ""), ("sub", ""), ("sup", ""), ("code", ""), ("kbd", ""),
            ("samp", ""), ("var", ""), ("cite", ""), ("q", ""), ("abbr", " title=\"abbreviation\""),
            ("time", " datetime=\"2026-01-01\""), ("data", " value=\"42\""), ("span", ""),
            ("font", " color=\"red\""), ("bdi", ""), ("bdo", " dir=\"rtl\""),
            ("label", ""), ("output", ""), ("ruby", ""), ("rt", ""),
            ("rp", ""), ("dfn", ""), ("address", ""), ("tt", ""), ("big", ""),
            ("center", ""), ("nobr", ""), ("span", " class=\"highlight\""),
            ("span", " style=\"font-weight: bold\""), ("code", " class=\"language-swift\""),
        ]
        return tags.enumerated().map { index, item in
            let token = "inline-\(index + 1)"
            return make(
                "inline", "行内标签", index + 1, "<\(item.0)> \(token)",
                "<p>before <\(item.0)\(item.1)>\(token)</\(item.0)> after</p>", [token, "before", "after"])
        }
    }

    private static func headingScenarios() -> [HTMLTestScenario] {
        var result: [HTMLTestScenario] = []
        let attributes = ["", " class=\"title\"", " id=\"heading\"", " style=\"color: red\"", " align=\"center\""]
        for level in 1...6 {
            for (variant, attribute) in attributes.enumerated() {
                let index = result.count + 1
                let token = "heading-\(level)-\(variant + 1)"
                result.append(make(
                    "heading", "标题与段落", index, "h\(level) 属性变体 \(variant + 1)",
                    "<h\(level)\(attribute)>\(token)</h\(level)>", [token]))
            }
        }
        let paragraphs = [
            "<p>paragraph-1</p>",
            "<p class=\"lead\">paragraph-2</p>",
            "<p style=\"text-align: center\">paragraph-3</p>",
            "<div>paragraph-4</div>",
            "<div><p>paragraph-5</p></div>",
            "<pre>paragraph-6\n  indented</pre>",
            "<blockquote>paragraph-7</blockquote>",
            "<p>paragraph-8<br>after-break</p>",
            "<p>paragraph-9&nbsp;with-space</p>",
            "<p lang=\"zh-CN\">paragraph-10 中文</p>",
        ]
        for (offset, html) in paragraphs.enumerated() {
            let index = result.count + 1
            let token = "paragraph-\(offset + 1)"
            result.append(make("heading", "标题与段落", index, "段落变体 \(offset + 1)", html, [token]))
        }
        return result
    }

    private static func listScenarios() -> [HTMLTestScenario] {
        let bodies: [(String, String, String)] = [
            ("ul", "", "<li>item-1</li>"),
            ("ul", "", "<li>item-2<ul><li>nested-2</li></ul></li>"),
            ("ol", "", "<li>item-3</li><li>second-3</li>"),
            ("ol", " start=\"5\"", "<li>item-4</li>"),
            ("ol", " reversed", "<li>item-5</li><li>second-5</li>"),
            ("ol", " type=\"A\"", "<li>item-6</li>"),
            ("ol", "", "<li value=\"7\">item-7</li>"),
            ("dl", "", "<dt>term-8</dt><dd>item-8</dd>"),
            ("ul", "", "<li>item-9<ol><li>nested-9</li></ol></li>"),
            ("menu", "", "<li>item-10</li>"),
        ]
        let variants = ["", " class=\"list\"", " style=\"padding-left: 24px\"", " data-kind=\"demo\""]
        return bodies.enumerated().flatMap { bodyIndex, body in
            variants.enumerated().map { variant, extra in
                let index = bodyIndex * variants.count + variant + 1
                let expected = bodyIndex == 0 ? "item-1" : (bodyIndex == 9 ? "item-10" : "item-\(bodyIndex + 1)")
                return make(
                    "list", "列表", index, "列表结构 \(bodyIndex + 1)，属性 \(variant + 1)",
                    "<\(body.0)\(body.1)\(extra)>\(body.2)</\(body.0)>", [expected])
            }
        }
    }

    private static func tableScenarios() -> [HTMLTestScenario] {
        let bodies = [
            "<tr><td>cell-1</td></tr>",
            "<tr><th>cell-2</th><td>value-2</td></tr>",
            "<caption>cell-3</caption><tr><td>value-3</td></tr>",
            "<thead><tr><th>cell-4</th></tr></thead><tbody><tr><td>value-4</td></tr></tbody>",
            "<tfoot><tr><td>cell-5</td></tr></tfoot>",
            "<tr><td rowspan=\"2\">cell-6</td><td>value-6</td></tr>",
            "<tr><td colspan=\"2\">cell-7</td></tr>",
            "<colgroup><col span=\"2\"></colgroup><tr><td>cell-8</td></tr>",
            "<tr><th scope=\"row\">cell-9</th><td>value-9</td></tr>",
            "<tr><td>cell-10<table><tr><td>nested-10</td></tr></table></td></tr>",
        ]
        let attributes = ["", " border=\"1\"", " style=\"width: 100%\"", " data-table=\"demo\""]
        return bodies.enumerated().flatMap { bodyIndex, body in
            attributes.enumerated().map { variant, attribute in
                let index = bodyIndex * attributes.count + variant + 1
                return make(
                    "table", "表格", index, "表格结构 \(bodyIndex + 1)，属性 \(variant + 1)",
                    "<table\(attribute)>\(body)</table>", ["cell-\(bodyIndex + 1)"])
            }
        }
    }

    private static func linkAndMediaScenarios() -> [HTMLTestScenario] {
        let links = [
            "https://example.com", "http://example.com", "mailto:test@example.com", "tel:+123456789",
            "sms:+123456789", "geo:37.7,-122.4", "ftp://example.com/file", "relative/path", "/root/path",
            "#fragment", "?query=value", "/unicode/中文", "/encoded%20path", "https://example.com?a=1&amp;b=2",
            "https://example.com|title=Example", "https://example.com|target=_blank", "https://example.com|rel=nofollow",
            "//cdn.example.com/resource", "custom:resource", "https://example.com/path#section",
        ]
        var result = links.enumerated().map { index, value in
            let parts = value.split(separator: "|", maxSplits: 1).map(String.init)
            let href = parts[0]
            var extra = ""
            if parts.count == 2 {
                let attribute = parts[1].split(separator: "=", maxSplits: 1).map(String.init)
                extra = " \(attribute[0])=\"\(attribute[1])\""
            }
            let token = "link-\(index + 1)"
            return make(
                "link", "链接与媒体", index + 1, "链接目标 \(index + 1)",
                "<p>before <a href=\"\(href)\"\(extra)>\(token)</a> after</p>", [token])
        }
        let pixel = "data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw=="
        let media = [
            "<img src=\"\(pixel)\" alt=\"pixel\">", "<img src=\"Oliver.jpg\" alt=\"bundle\">",
            "<img src=\"missing.png\" alt=\"missing\">", "<img src=\"\(pixel)\" width=\"40\" height=\"20\">",
            "<img src=\"\(pixel)\" style=\"width: 30px\">", "<picture><img src=\"\(pixel)\" alt=\"picture\"></picture>",
            "<video controls>fallback-video</video>", "<video><source src=\"movie.mp4\">fallback-source</video>",
            "<audio controls>fallback-audio</audio>", "<audio><source src=\"sound.mp3\">fallback-audio-source</audio>",
            "<iframe src=\"https://example.com\">fallback-iframe</iframe>", "<canvas>fallback-canvas</canvas>",
            "<embed src=\"resource.pdf\">", "<object data=\"resource.pdf\">fallback-object</object>",
            "<svg width=\"20\" height=\"20\"><text>svg-text</text></svg>", "<figure><img src=\"\(pixel)\"><figcaption>caption-media</figcaption></figure>",
            "<video><track src=\"captions.vtt\">fallback-track</video>", "<img src=\"\(pixel)\" usemap=\"#map\">",
            "<map name=\"map\"><area href=\"https://example.com\" alt=\"area\"></map>area-text", "<a href=\"https://example.com\"><img src=\"\(pixel)\" alt=\"linked-image\"></a>",
        ]
        for (offset, html) in media.enumerated() {
            let index = result.count + 1
            let token = "media-\(offset + 1)"
            result.append(make(
                "link", "链接与媒体", index, "图片或媒体 \(offset + 1)",
                "<p>before-\(token) \(html) after-\(token)</p>", ["before-\(token)", "after-\(token)"]))
        }
        return result
    }

    private static func formScenarios() -> [HTMLTestScenario] {
        let types = [
            "text", "password", "email", "number", "tel", "url", "search", "date", "time", "datetime-local",
            "month", "week", "color", "range", "checkbox", "radio", "file", "submit", "reset", "button",
        ]
        var result = types.enumerated().map { index, type in
            let token = "input-\(index + 1)"
            return make(
                "form", "表单", index + 1, "input type=\(type)",
                "<form><label>\(token)<input type=\"\(type)\" name=\"field\"></label></form>", [token])
        }
        let controls = [
            "<textarea>control-1</textarea>",
            "<select><option>control-2</option></select>",
            "<label>control-3<input type=\"checkbox\" checked></label>",
            "<label>control-4<input type=\"radio\" disabled></label>",
            "<select multiple><option>control-5</option></select>",
            "<select><optgroup label=\"group\"><option>control-6</option></optgroup></select>",
            "<fieldset><legend>control-7</legend></fieldset>",
            "<form action=\"/submit\"><button>control-8</button></form>",
            "<button type=\"button\">control-9</button>",
            "<datalist><option value=\"control-10\">control-10</option></datalist>",
            "<progress value=\"5\" max=\"10\">control-11</progress>",
            "<meter value=\"0.5\">control-12</meter>",
            "<output>control-13</output>",
            "<label for=\"field\">control-14</label><input id=\"field\">",
            "<label>control-15<input placeholder=\"placeholder\"></label>",
            "<label>control-16<input required></label>",
            "<label>control-17<input readonly></label>",
            "<label>control-18<input maxlength=\"10\"></label>",
            "<label>control-19<input size=\"20\"></label>",
            "<form><fieldset><legend>control-20</legend><input></fieldset></form>",
        ]
        for (offset, html) in controls.enumerated() {
            let index = result.count + 1
            result.append(make(
                "form", "表单", index, "表单控件 \(offset + 1)", html, ["control-\(offset + 1)"]))
        }
        return result
    }

    private static func styleScenarios() -> [HTMLTestScenario] {
        let declarations = [
            "color: red", "background-color: yellow", "font-weight: bold", "font-style: italic",
            "text-decoration: underline", "text-decoration: line-through", "font-size: 20px", "font-family: Courier",
            "text-align: center", "text-align: right", "line-height: 1.5", "letter-spacing: 2px",
            "margin: 8px", "padding: 8px", "border: 1px solid red", "width: 200px",
            "height: 50px", "vertical-align: super", "white-space: pre", "opacity: 0.8",
        ]
        return declarations.enumerated().flatMap { index, declaration in
            let inlineToken = "style-\(index + 1)"
            let sheetToken = "sheet-\(index + 1)"
            return [
                make(
                    "style", "CSS 样式", index * 2 + 1, "行内 \(declaration)",
                    "<p><span style=\"\(declaration)\">\(inlineToken)</span></p>", [inlineToken]),
                make(
                    "style", "CSS 样式", index * 2 + 2, "样式表 \(declaration)",
                    "<style>.sample-\(index) { \(declaration); }</style><p class=\"sample-\(index)\">\(sheetToken)</p>", [sheetToken]),
            ]
        }
    }

    private static func entityScenarios() -> [HTMLTestScenario] {
        let entities: [(String, String)] = [
            ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&apos;", "'"),
            ("&nbsp;", "\u{00A0}"), ("&copy;", "©"), ("&reg;", "®"), ("&trade;", "™"), ("&eacute;", "é"),
            ("&agrave;", "à"), ("&ouml;", "ö"), ("&uuml;", "ü"), ("&ntilde;", "ñ"), ("&aring;", "å"),
            ("&aelig;", "æ"), ("&oslash;", "ø"), ("&szlig;", "ß"), ("&pound;", "£"), ("&yen;", "¥"),
            ("&euro;", "€"), ("&cent;", "¢"), ("&sect;", "§"), ("&para;", "¶"), ("&middot;", "·"),
            ("&laquo;", "«"), ("&raquo;", "»"), ("&ldquo;", "“"), ("&rdquo;", "”"), ("&lsquo;", "‘"),
            ("&rsquo;", "’"), ("&hellip;", "…"), ("&mdash;", "—"), ("&ndash;", "–"), ("&times;", "×"),
            ("&divide;", "÷"), ("&plusmn;", "±"), ("&#8800;", "≠"), ("&#x2264;", "≤"), ("&#128512;", "😀"),
        ]
        return entities.enumerated().map { index, entity in
            let token = "entity-\(index + 1)"
            return make(
                "entity", "实体与字符", index + 1, "实体 \(entity.0)",
                "<p>\(token) \(entity.0) tail-\(index + 1)</p>", [token, entity.1, "tail-\(index + 1)"])
        }
    }

    private static func semanticScenarios() -> [HTMLTestScenario] {
        let tags = [
            "article", "section", "nav", "aside", "header", "footer", "main", "figure", "figcaption", "details",
            "summary", "dialog", "address", "hr", "br", "wbr", "div", "span", "blockquote", "center",
        ]
        let voidTags: Set<String> = ["hr", "br", "wbr"]
        return tags.enumerated().flatMap { index, tag in
            [" class=\"semantic\"", " style=\"display: block\""].enumerated().map { variant, attribute in
                let scenarioIndex = index * 2 + variant + 1
                let token = "semantic-\(index + 1)-\(variant + 1)"
                let html = voidTags.contains(tag)
                    ? "<p>before-\(token) <\(tag)\(attribute)> after-\(token)</p>"
                    : "<\(tag)\(attribute)>\(token)</\(tag)>"
                return make("semantic", "语义与布局", scenarioIndex, "<\(tag)> 变体 \(variant + 1)", html, [token])
            }
        }
    }

    private static func recoveryAndMixedScenarios() -> [HTMLTestScenario] {
        let malformed = [
            "<b>recovery-1", "<span>recovery-2", "<p>recovery-3", "<ul><li>recovery-4</ul>",
            "<table><tr><td>recovery-5</table>", "<b><i>recovery-6</b></i>", "before</b>recovery-7",
            "<p class=unquoted>recovery-8</p>", "<p class=\"a\" class=\"b\">recovery-9</p>",
            "<DIV>recovery-10</DIV>", "<SpAn>recovery-11</sPaN>", "<p>recovery-12<br>after</p>",
            "<!-- comment --><p>recovery-13</p>", "<p title=\"a > b\">recovery-14</p>",
            "<p>recovery-15 &unknown; tail</p>", "<p>recovery-16 &amp tail</p>",
            "<a href=\"https://example.com\">recovery-17", "<ul><li>recovery-18<li>second-18</ul>",
            "<table><tr><td>recovery-19<td>second-19</table>", "<p>before &lt; recovery-20 &gt; after</p>",
        ]
        var result = malformed.enumerated().map { index, html in
            make(
                "recovery", "容错与混排", index + 1, "异常恢复 \(index + 1)", html,
                ["recovery-\(index + 1)"])
        }
        let mixed = [
            "<h1>mixed-1</h1><p>body-1 <b>bold</b></p>",
            "<div><h2>mixed-2</h2><ul><li>item</li></ul></div>",
            "<p>mixed-3 <a href=\"https://example.com\">link</a> and <i>italic</i></p>",
            "<table><tr><th>mixed-4</th></tr><tr><td><b>bold-cell</b></td></tr></table>",
            "<form><label>mixed-5<input></label><button>submit</button></form>",
            "<style>.x{color:red}</style><p class=\"x\">mixed-6</p>",
            "<blockquote><p>mixed-7</p><footer>source</footer></blockquote>",
            "<p>mixed-8 &copy; &amp; &#128512;</p>",
            "<section><article><h3>mixed-9</h3><p>article-body</p></article></section>",
            "<ul><li>mixed-10<ol><li>nested</li></ol></li></ul>",
            "<pre><code>mixed-11 &lt;tag&gt;</code></pre>",
            "<p><del>mixed-12</del><ins>inserted</ins><mark>marked</mark></p>",
            "<p><sub>mixed-13</sub> normal <sup>supplement</sup></p>",
            "<div style=\"text-align:center\"><span style=\"font-weight:bold\">mixed-14</span></div>",
            "<p><a href=\"https://example.com\"><img src=\"missing.png\" alt=\"mixed-15\"></a> mixed-15 linked</p>",
            "<details><summary>mixed-16</summary><p>details-body</p></details>",
            "<dl><dt>mixed-17</dt><dd>definition</dd></dl>",
            "<p>mixed-18<br>line-two<hr>line-three</p>",
            "<p>mixed-19 <span data-a=\"1\" data-b=\"2\">attributes</span></p>",
            "<html><body><h1>mixed-20</h1><p>full-document</p></body></html>",
        ]
        for (offset, html) in mixed.enumerated() {
            let index = result.count + 1
            result.append(make(
                "recovery", "容错与混排", index, "混合文档 \(offset + 1)", html,
                ["mixed-\(offset + 1)"]))
        }
        return result
    }
}

enum HTMLTestScenarioValidator {
    static func validate() -> [String] {
        var failures: [String] = []
        var ids: Set<String> = []
        if HTMLTestScenarioCatalog.all.count < 300 {
            failures.append("场景总数不足: \(HTMLTestScenarioCatalog.all.count)")
        }
        let view = MarkdownView(frame: .zero, textContainer: nil)
        for scenario in HTMLTestScenarioCatalog.all {
            if !ids.insert(scenario.id).inserted {
                failures.append("\(scenario.id): ID 重复")
            }
            view.html = scenario.html
            let output = view.attributedText.string
            if output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                failures.append("\(scenario.id): 渲染为空")
                continue
            }
            for expected in scenario.expectedText where !output.contains(expected) {
                let escapedOutput = output.debugDescription
                failures.append("\(scenario.id): 缺少 \(expected.debugDescription)，输出 \(escapedOutput)")
            }
        }
        return failures
    }
}
