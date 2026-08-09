import XCTest

/// 移植自 org.commonmark.testutil.Asserts
public enum Asserts {

    public static func assertRendering(
        _ source: String, expected expectedRendering: String, actual actualRendering: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        // include source for better assertion errors
        let expected = showTabs(expectedRendering + "\n\n" + source)
        let actual = showTabs(actualRendering + "\n\n" + source)
        XCTAssertEqual(actual, expected, file: file, line: line)
    }

    public static func showTabs(_ s: String) -> String {
        // Tabs are shown as "rightwards arrow" for easier comparison
        s.replacingOccurrences(of: "\t", with: "\u{2192}")
    }
}
