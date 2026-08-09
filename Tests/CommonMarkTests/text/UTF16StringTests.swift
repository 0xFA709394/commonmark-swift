import XCTest
@testable import CommonMark

/// UTF-16 字符串基础设施的语义契约测试(对应 Java String.length/charAt/substring 语义)。
final class UTF16StringTests: XCTestCase {

    func testUtf16Count() {
        XCTAssertEqual("".utf16Count, 0)
        XCTAssertEqual("abc".utf16Count, 3)
        XCTAssertEqual("a\u{1F600}b".utf16Count, 4)  // 😀 占 2 个 UTF-16 码元
        XCTAssertEqual("é".utf16Count, 1)
    }

    func testCharAt() {
        XCTAssertEqual("abc".charAt(1), "b")
        // 偏移落在代理对内(前后半)都返回完整字符
        XCTAssertEqual("a\u{1F600}b".charAt(1), "\u{1F600}")
        XCTAssertEqual("a\u{1F600}b".charAt(2), "\u{1F600}")
        XCTAssertEqual("a\u{1F600}b".charAt(3), "b")
    }

    func testCharAtIsScalarLevelNotGraphemeCluster() {
        // "\r\n" 在 Swift 中是一个字素簇,但解析需要标量级语义(等价 Java charAt)
        XCTAssertEqual("a\r\nb".charAt(1), "\r")
        XCTAssertEqual("a\r\nb".charAt(2), "\n")
        // e + 组合音符(U+0301):两个标量,Java charAt 分别返回
        let combined = "e\u{0301}"
        XCTAssertEqual(combined.utf16Count, 2)
        XCTAssertEqual(combined.charAt(0), "e")
        XCTAssertEqual(combined.charAt(1), "\u{0301}")
    }

    func testUtf16Substring() {
        XCTAssertEqual("hello".utf16Substring(from: 1, to: 4), "ell")
        XCTAssertEqual("abc".utf16Substring(from: 0, to: 3), "abc")
        XCTAssertEqual("abc".utf16Substring(from: 3, to: 3), "")
        XCTAssertEqual("a\u{1F600}b".utf16Substring(from: 1, to: 3), "\u{1F600}")
        XCTAssertEqual("a\u{1F600}b".utf16Substring(from: 0, to: 4), "a\u{1F600}b")
    }
}
