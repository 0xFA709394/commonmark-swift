import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/parser/beta/LinkProcessorTest.java
final class LinkProcessorTests: XCTestCase {

    func testLinkResultFactoriesAndMarkerConfiguration() {
        let position = Position(lineIndex: 0, index: 1)
        let link = Link("/url", nil)
        let wrap = LinkResult.wrapText(in: link, at: position)

        XCTAssertTrue(wrap.node === link)
        XCTAssertEqual(wrap.position, position)
        if case .wrap = wrap.type {} else { XCTFail("Expected a wrapping result") }
        XCTAssertFalse(wrap.isIncludeMarker)
        XCTAssertTrue(wrap.includingMarker() === wrap)
        XCTAssertTrue(wrap.isIncludeMarker)

        let footnote = Text("footnote")
        let replacement = LinkResult.replace(with: footnote, at: position)
        XCTAssertTrue(replacement.node === footnote)
        XCTAssertEqual(replacement.position, position)
        if case .replace = replacement.type {} else { XCTFail("Expected a replacement result") }
    }

    func testLinkMarkerShouldNotBeIncludedByDefault() {
        // If a link marker is registered but is not processed, the built-in link processor
        // shouldn't consume it. And by default, other processors shouldn't consume it either
        // (by accident). So requiring processors to opt into including the marker is better
        // than requiring them to opt out, because processors that look for a marker already
        // need to write some code to deal with the marker anyway, and will have tests ensuring
        // that the marker is part of the parsed node, not the text.
        let parser = Parser { $0.linkMarkers = ["^"] }
        let doc = parser.parse("^[test](url)")
        let link: Link = Nodes.find(doc, Link.self)
        XCTAssertEqual(link.destination, "url")
        XCTAssertEqual((link.previous as! Text).literal, "^")
    }
}
