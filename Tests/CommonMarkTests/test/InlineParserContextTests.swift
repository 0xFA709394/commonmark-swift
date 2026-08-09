import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/InlineParserContextTest.java
final class InlineParserContextTests: XCTestCase {

    func testLabelShouldBeOriginalNotNormalized() {
        let inlineParserFactory = CapturingInlineParserFactory()

        let parser = Parser.builder().inlineParserFactory(inlineParserFactory).build()
        let input = "[link with special label][FooBarBaz]\n\n[foobarbaz]: /url"

        let rendered = HtmlRenderer.builder().build().render(parser.parse(input))

        // Lookup should pass original label to context
        XCTAssertEqual(inlineParserFactory.lookups, ["FooBarBaz"])

        // Context should normalize label for finding reference
        XCTAssertEqual(rendered, "<p><a href=\"/url\">link with special label</a></p>\n")
    }

    final class CapturingInlineParserFactory: InlineParserFactory {

        // 用引用类型在工厂与包装上下文间共享 lookups
        let lookupsBox = LookupsBox()

        final class LookupsBox {
            var values: [String] = []
        }

        var lookups: [String] { lookupsBox.values }

        func create(_ inlineParserContext: InlineParserContext) -> InlineParser {
            let wrappedContext = WrappedContext(inner: inlineParserContext, lookupsBox: lookupsBox)
            return InlineParserImpl(wrappedContext)
        }

        private final class WrappedContext: InlineParserContext {
            let inner: InlineParserContext
            let lookupsBox: LookupsBox

            init(inner: InlineParserContext, lookupsBox: LookupsBox) {
                self.inner = inner
                self.lookupsBox = lookupsBox
            }

            var customInlineContentParserFactories: [any InlineContentParserFactory] {
                inner.customInlineContentParserFactories
            }

            var customDelimiterProcessors: [any DelimiterProcessor] {
                inner.customDelimiterProcessors
            }

            var customLinkProcessors: [any LinkProcessor] {
                inner.customLinkProcessors
            }

            var customLinkMarkers: Set<Character> {
                inner.customLinkMarkers
            }

            var maxInlineNesting: Int {
                inner.maxInlineNesting
            }

            func getLinkReferenceDefinition(_ label: String) -> LinkReferenceDefinition? {
                getDefinition(LinkReferenceDefinition.self, label)
            }

            func getDefinition<D>(_ type: D.Type, _ label: String) -> D? {
                lookupsBox.values.append(label)
                return inner.getDefinition(type, label)
            }
        }
    }
}
