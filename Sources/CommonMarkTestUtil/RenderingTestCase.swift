import XCTest

/// 移植自 org.commonmark.testutil.RenderingTestCase(Java 为抽象基类;Swift 用协议 + 扩展)
public protocol RenderingTestCase {
    func render(_ source: String) -> String
}

extension RenderingTestCase {
    public func assertRendering(
        _ source: String, _ expectedResult: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        Asserts.assertRendering(source, expected: expectedResult, actual: render(source), file: file, line: line)
    }
}
