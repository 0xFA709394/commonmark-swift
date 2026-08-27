import XCTest
@testable import CommonMark

/// 回归:渲染器上下文与 NodeRenderer 互相强持有(context → map → renderer → context),
/// 在 Java 由 GC 处理,Swift ARC 下每次 render 泄漏整棵对象图。render 结束后必须断链。
final class RendererLifecycleTests: XCTestCase {

    final class ProbeNodeRenderer: NodeRenderer {
        let nodeTypes: [Node.Type] = [Document.self]
        func render(_ node: Node) {}
    }

    struct HtmlProbeFactory: HtmlNodeRendererFactory {
        let onCreate: (ProbeNodeRenderer) -> Void
        func create(_ context: any HtmlNodeRendererContext) -> NodeRenderer {
            let probe = ProbeNodeRenderer()
            onCreate(probe)
            return probe
        }
    }

    struct MarkdownProbeFactory: MarkdownNodeRendererFactory {
        let onCreate: (ProbeNodeRenderer) -> Void
        var specialCharacters: Set<Character> { [] }
        func create(_ context: any MarkdownNodeRendererContext) -> NodeRenderer {
            let probe = ProbeNodeRenderer()
            onCreate(probe)
            return probe
        }
    }

    struct TextContentProbeFactory: TextContentNodeRendererFactory {
        let onCreate: (ProbeNodeRenderer) -> Void
        func create(_ context: any TextContentNodeRendererContext) -> NodeRenderer {
            let probe = ProbeNodeRenderer()
            onCreate(probe)
            return probe
        }
    }

    private lazy var document: Node = Parser.builder().build().parse("hello *world*")

    func testHtmlRenderDoesNotLeakNodeRenderers() {
        weak var weakProbe: ProbeNodeRenderer?
        var created = false
        autoreleasepool {
            let renderer = HtmlRenderer.builder()
                .nodeRendererFactory(HtmlProbeFactory { weakProbe = $0; created = true })
                .build()
            _ = renderer.render(document)
        }
        XCTAssertTrue(created, "工厂应被调用")
        XCTAssertNil(weakProbe, "render 结束后 NodeRenderer 应被释放(渲染上下文存在循环引用)")
    }

    func testMarkdownRenderDoesNotLeakNodeRenderers() {
        weak var weakProbe: ProbeNodeRenderer?
        var created = false
        autoreleasepool {
            let renderer = MarkdownRenderer.builder()
                .nodeRendererFactory(MarkdownProbeFactory { weakProbe = $0; created = true })
                .build()
            _ = renderer.render(document)
        }
        XCTAssertTrue(created, "工厂应被调用")
        XCTAssertNil(weakProbe, "render 结束后 NodeRenderer 应被释放(渲染上下文存在循环引用)")
    }

    func testTextContentRenderDoesNotLeakNodeRenderers() {
        weak var weakProbe: ProbeNodeRenderer?
        var created = false
        autoreleasepool {
            let renderer = TextContentRenderer.builder()
                .nodeRendererFactory(TextContentProbeFactory { weakProbe = $0; created = true })
                .build()
            _ = renderer.render(document)
        }
        XCTAssertTrue(created, "工厂应被调用")
        XCTAssertNil(weakProbe, "render 结束后 NodeRenderer 应被释放(渲染上下文存在循环引用)")
    }

    func testRepeatedRendersStillWork() {
        let renderer = HtmlRenderer.builder().build()
        XCTAssertEqual(renderer.render(document), "<p>hello <em>world</em></p>\n")
        XCTAssertEqual(renderer.render(document), "<p>hello <em>world</em></p>\n")
    }
}
