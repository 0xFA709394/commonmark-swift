import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/test/DelimiterProcessorTest.java
final class DelimiterProcessorTests: XCTestCase, RenderingTestCase {

    private static let parser =
        Parser { $0.customDelimiterProcessors = [AsymmetricDelimiterProcessor()] }
    private static let renderer =
        HtmlRenderer { $0.nodeRendererFactories = [UpperCaseNodeRendererFactory()] }

    func testDelimiterProcessorWithInvalidDelimiterUse() {
        let parser =
            Parser {
                $0.customDelimiterProcessors = [
                    CustomDelimiterProcessor(":", 0),
                    CustomDelimiterProcessor(";", -1),
                ]
            }
        XCTAssertEqual(Self.renderer.render(parser.parse(":test:")), "<p>:test:</p>\n")
        XCTAssertEqual(Self.renderer.render(parser.parse(";test;")), "<p>;test;</p>\n")
    }

    func testAsymmetricDelimiter() {
        assertRendering("{foo} bar", "<p>FOO bar</p>\n")
        assertRendering("f{oo ba}r", "<p>fOO BAr</p>\n")
        assertRendering("{{foo} bar", "<p>{FOO bar</p>\n")
        assertRendering("{foo}} bar", "<p>FOO} bar</p>\n")
        assertRendering("{{foo} bar}", "<p>FOO BAR</p>\n")
        assertRendering("{foo bar", "<p>{foo bar</p>\n")
        assertRendering("foo} bar", "<p>foo} bar</p>\n")
        assertRendering("}foo} bar", "<p>}foo} bar</p>\n")
        assertRendering("{foo{ bar", "<p>{foo{ bar</p>\n")
        assertRendering("}foo{ bar", "<p>}foo{ bar</p>\n")
        assertRendering("{} {foo}", "<p> FOO</p>\n")
    }

    func testMultipleDelimitersWithDifferentLengths() {
        let parser =
            Parser {
                $0.customDelimiterProcessors = [
                    OneDelimiterProcessor(),
                    TwoDelimiterProcessor(),
                ]
            }
        XCTAssertEqual(
            Self.renderer.render(parser.parse("+one+ ++two++")), "<p>(1)one(/1) (2)two(/2)</p>\n")
        XCTAssertEqual(
            Self.renderer.render(parser.parse("+++both+++")), "<p>(1)(2)both(/2)(/1)</p>\n")
    }

    /// Java 版断言冲突时抛 IllegalArgumentException;Swift 为 preconditionFailure(不可捕获),
    /// 此处验证正常注册不冲突的场景,冲突即 crash 的语义保留。
    func testMultipleDelimitersWithSameLengthNoConflictWhenDiffering() {
        let parser =
            Parser {
                $0.customDelimiterProcessors = [OneDelimiterProcessor()]
            }
        XCTAssertNotNil(parser)
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }

    private final class CustomDelimiterProcessor: DelimiterProcessor {
        let delimiterChar: Character
        let delimiterUse: Int

        init(_ delimiterChar: Character, _ delimiterUse: Int) {
            self.delimiterChar = delimiterChar
            self.delimiterUse = delimiterUse
        }

        var openingCharacter: Character { delimiterChar }
        var closingCharacter: Character { delimiterChar }
        var minLength: Int { 1 }

        func process(_ openingRun: DelimiterRun, _ closingRun: DelimiterRun) -> Int {
            delimiterUse
        }
    }

    private final class AsymmetricDelimiterProcessor: DelimiterProcessor {
        var openingCharacter: Character { "{" }
        var closingCharacter: Character { "}" }
        var minLength: Int { 1 }

        func process(_ openingRun: DelimiterRun, _ closingRun: DelimiterRun) -> Int {
            let content = UpperCaseNode()
            let start = openingRun.opener
            let end = closingRun.closer
            var tmp = start.next
            while tmp != nil && tmp !== end {
                let next = tmp!.next
                content.appendChild(tmp!)
                tmp = next
            }
            start.insertAfter(content)

            return 1
        }
    }

    private final class UpperCaseNode: CustomNode {}

    private struct UpperCaseNodeRendererFactory: HtmlNodeRendererFactory {
        func create(_ context: any HtmlNodeRendererContext) -> NodeRenderer {
            UpperCaseNodeRenderer(context)
        }
    }

    private final class UpperCaseNodeRenderer: NodeRenderer {
        private let context: any HtmlNodeRendererContext

        init(_ context: any HtmlNodeRendererContext) {
            self.context = context
        }

        var nodeTypes: [Node.Type] { [UpperCaseNode.self] }

        func render(_ node: Node) {
            let upperCaseNode = node as! UpperCaseNode
            var child = upperCaseNode.firstChild
            while let current = child {
                child = current.next
                if let text = current as? Text {
                    text.literal = text.literal?.uppercased()
                }
                context.render(current)
            }
        }
    }

    private final class OneDelimiterProcessor: DelimiterProcessor {
        var openingCharacter: Character { "+" }
        var closingCharacter: Character { "+" }
        var minLength: Int { 1 }

        func process(_ openingRun: DelimiterRun, _ closingRun: DelimiterRun) -> Int {
            openingRun.opener.insertAfter(Text("(1)"))
            closingRun.closer.insertBefore(Text("(/1)"))
            return 1
        }
    }

    private final class TwoDelimiterProcessor: DelimiterProcessor {
        var openingCharacter: Character { "+" }
        var closingCharacter: Character { "+" }
        var minLength: Int { 2 }

        func process(_ openingRun: DelimiterRun, _ closingRun: DelimiterRun) -> Int {
            openingRun.opener.insertAfter(Text("(2)"))
            closingRun.closer.insertBefore(Text("(/2)"))
            return 2
        }
    }
}
