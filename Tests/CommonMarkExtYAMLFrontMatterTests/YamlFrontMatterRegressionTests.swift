import XCTest
import CommonMark
import CommonMarkExtYAMLFrontMatter

/// 回归测试:YAML front matter 扩展的缺陷修复
final class YamlFrontMatterRegressionTests: XCTestCase {

    private static let extensions: [any Extension] = [YamlFrontMatterExtension.create()]
    private let parser = Parser.builder().extensions(YamlFrontMatterRegressionTests.extensions).build()

    private func getFrontMatterData(_ input: String) -> [String: [String]] {
        let document = parser.parse(input)
        return YamlFrontMatterVisitor.readData(document)
    }

    // MARK: - 缺陷 1: 单字符引号值导致进程崩溃

    func testSingleCharSingleQuoteValueDoesNotCrash() {
        let data = getFrontMatterData("---\nkey: '\n---\n")
        XCTAssertEqual(data["key"], ["'"])
    }

    func testSingleCharDoubleQuoteValueDoesNotCrash() {
        let data = getFrontMatterData("---\nkey: \"\n---\n")
        XCTAssertEqual(data["key"], ["\""])
    }

    func testSingleCharSingleQuoteListItemDoesNotCrash() {
        let data = getFrontMatterData("---\nlist:\n  - '\n---\n")
        XCTAssertEqual(data["list"], ["'"])
    }

    func testMultiCharQuotedValuesStillUnquoted() {
        let data = getFrontMatterData("---\nsingle: 'abc'\ndouble: \"abc\"\n---\n")
        XCTAssertEqual(data["single"], ["abc"])
        XCTAssertEqual(data["double"], ["abc"])
    }

    // MARK: - 缺陷 2: 未闭合 front matter 丢失最后一个键

    func testUnclosedFrontMatterKeepsAllKeys() {
        let data = getFrontMatterData("---\nkey1: a\nkey2: b")
        XCTAssertEqual(data.count, 2)
        XCTAssertEqual(data["key1"], ["a"])
        XCTAssertEqual(data["key2"], ["b"])
    }

    func testUnclosedFrontMatterKeepsTrailingList() {
        let data = getFrontMatterData("---\nkey1: a\nlist:\n  - x\n  - y")
        XCTAssertEqual(data.count, 2)
        XCTAssertEqual(data["key1"], ["a"])
        XCTAssertEqual(data["list"], ["x", "y"])
    }

    func testClosedFrontMatterDoesNotDuplicateLastKey() {
        let data = getFrontMatterData("---\nkey1: a\nkey2: b\n---\n")
        XCTAssertEqual(data.count, 2)
        XCTAssertEqual(data["key2"], ["b"])
    }
}
