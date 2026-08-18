import XCTest
import CommonMark

/// 内化 HTML 解析器(源自 XMLKit/libxml2 SAX)冒烟测试:验证 C 桥接线正确。
final class HTMLParserSmokeTests: XCTestCase {

    func testParsesSimpleDocument() async {
        let parser = HTMLParser(data: Data("<p>Hello <b>World</b></p>".utf8), encoding: .utf8)
        var events: [HTMLParserEvent] = []
        for await event in parser.parseEvents() {
            events.append(event)
        }
        XCTAssertTrue(events.contains(.startDocument))
        XCTAssertTrue(events.contains(.startElement(name: "p", attributes: [:])))
        XCTAssertTrue(events.contains(.characters("Hello ")))
        XCTAssertTrue(events.contains(.startElement(name: "b", attributes: [:])))
        XCTAssertTrue(events.contains(.characters("World")))
        XCTAssertTrue(events.contains(.endElement(name: "b")))
        XCTAssertTrue(events.contains(.endElement(name: "p")))
        XCTAssertTrue(events.contains(.endDocument))
    }

    func testMalformedHtmlRecovered() async {
        let parser = HTMLParser(data: Data("<div><span>unclosed".utf8), encoding: .utf8)
        var events: [HTMLParserEvent] = []
        for await event in parser.parseEvents() {
            events.append(event)
        }
        XCTAssertTrue(events.contains(.characters("unclosed")))
        XCTAssertTrue(events.contains(.endDocument))
    }
}
