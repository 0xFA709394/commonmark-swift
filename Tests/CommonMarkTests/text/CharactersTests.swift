import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/text/CharactersTest.java
final class CharactersTests: XCTestCase {

    func testIsPunctuation() {
        // From https://spec.commonmark.org/0.29/#ascii-punctuation-character
        let chars: [Character] = [
            // (U+0021–2F)
            "!", "\"", "#", "$", "%", "&", "'", "(", ")", "*", "+", ",", "-", ".", "/",
            // (U+003A–0040)
            ":", ";", "<", "=", ">", "?", "@",
            // (U+005B–0060)
            "[", "\\", "]", "^", "_", "`",
            // (U+007B–007E)
            "{", "|", "}", "~",
        ]

        for c in chars {
            XCTAssertTrue(Characters.isPunctuationCodePoint(c), "Expected to be punctuation: \(c)")
        }
    }

    func testIsBlank() {
        XCTAssertTrue(Characters.isBlank(""))
        XCTAssertTrue(Characters.isBlank(" "))
        XCTAssertTrue(Characters.isBlank("\t"))
        XCTAssertTrue(Characters.isBlank(" \t"))
        XCTAssertFalse(Characters.isBlank("a"))
        XCTAssertFalse(Characters.isBlank("\u{C}"))
    }
}
