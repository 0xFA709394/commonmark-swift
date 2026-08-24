import XCTest
@testable import CommonMark

/// Node 基础行为测试(Java `toString()` 等价物等)
final class NodeTests: XCTestCase {

    /// `description` 应通过 `CustomStringConvertible` 生效:
    /// 字符串插值、`String(describing:)`、`print` 都应得到 "ClassName{attributes}"。
    func testDescriptionViaStringConvertible() {
        let text = Text("hello")
        XCTAssertEqual(text.description, "Text{literal=hello}")
        XCTAssertEqual("\(text)", "Text{literal=hello}")
        XCTAssertEqual(String(describing: text), "Text{literal=hello}")
    }
}
