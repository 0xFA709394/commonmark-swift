import XCTest
import CommonMark

/// CocoaPods 集成冒烟测试:命名实体解码依赖 entities.txt 资源,
/// 若资源未随 pod 正确打包,Html5Entities 会 preconditionFailure 崩溃,本测试随即失败。
final class EntitiesSmokeTest: XCTestCase {

    func testNamedEntityDecoding() {
        let parser = Parser.builder().build()
        let renderer = HtmlRenderer.builder().build()
        let html = renderer.render(parser.parse("&amp; &copy;"))
        XCTAssertEqual(html, "<p>&amp; ©</p>\n")
    }
}
