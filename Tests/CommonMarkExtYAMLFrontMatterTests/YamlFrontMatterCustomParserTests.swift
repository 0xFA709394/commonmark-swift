import XCTest
import CommonMark
import CommonMarkExtYAMLFrontMatter
import CommonMarkTestUtil

/// 移植自 commonmark-ext-yaml-front-matter/.../YamlFrontMatterCustomParserTest.java
final class YamlFrontMatterCustomParserTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [
        YamlFrontMatterExtension(parserFactory: CustomParserFactory())
    ]
    private lazy var parser = Parser { $0.extensions = YamlFrontMatterCustomParserTests.extensions }
    private lazy var renderer = HtmlRenderer { $0.extensions = YamlFrontMatterCustomParserTests.extensions }

    func render(_ source: String) -> String {
        renderer.render(parser.parse(source))
    }

    func testSeparatorCanBePartOfRawContent() {
        let input = "---\nstring: '\n---\n'\n...\n\ngreat"
        let rendered = "<p>great</p>\n"

        let document = parser.parse(input)
        let content = YamlFrontMatterVisitor.readRawContent(document)

        XCTAssertEqual(content, "string: '\n---\n'\n")
        assertRendering(input, rendered)
    }

    /// Allows testing `SeparatorRole.content`
    private final class CustomParser: FrontMatterParser {
        private var content = ""
        private var separatorAsContent = false

        func onNextLine(_ block: YamlFrontMatterBlock, _ line: SourceLine) {
            content.append(line.content)
            content.append("\n")
        }

        func onEndingSeparator(_ block: YamlFrontMatterBlock, _ separator: SourceLine) -> SeparatorRole {
            if !separatorAsContent {
                content.append(separator.content)
                content.append("\n")
                separatorAsContent = true
                return .content
            } else {
                block.appendChild(YamlFrontMatterRawContent(content))
                return .blockEnd
            }
        }
    }

    private struct CustomParserFactory: FrontMatterParserFactory {
        func create() -> any FrontMatterParser {
            CustomParser()
        }
    }
}
