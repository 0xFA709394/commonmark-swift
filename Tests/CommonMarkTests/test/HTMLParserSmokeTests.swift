import XCTest
@testable import CommonMark
#if canImport(CommonMarkHTMLParserC)
import CommonMarkHTMLParserC
#endif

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

    // MARK: - 并发安全 / 资源泄漏回归测试

    /// libxml2 对 `<?target?>` 的 data 依版本可能传 NULL,事件不应被整体丢弃。
    /// 本机 libxml2 对 `<?php?>` 传 "?",其它版本传 NULL(修复后解码为 "")——
    /// 两种情况下事件都必须发出且 target 正确。
    func testProcessingInstructionWithoutDataEmitsEvent() async {
        let parser = HTMLParser(data: Data("<html><?php?></html>".utf8), encoding: .utf8)
        var events: [HTMLParserEvent] = []
        for await event in parser.parseEvents() {
            events.append(event)
        }
        let piTargets = events.compactMap { event -> String? in
            guard case .processingInstruction(let target, _) = event else { return nil }
            return target
        }
        XCTAssertEqual(piTargets, ["php"],
                       "PI without data must still be emitted, got: \(events)")
    }

    /// 带 data 的 PI 不应受可空化修复影响而回归。
    func testProcessingInstructionWithDataEmitsEvent() async {
        let parser = HTMLParser(data: Data("<html><?php echo 1; ?></html>".utf8), encoding: .utf8)
        var events: [HTMLParserEvent] = []
        for await event in parser.parseEvents() {
            events.append(event)
        }
        let pi = events.compactMap { event -> String? in
            guard case .processingInstruction(let target, let data) = event else { return nil }
            return "\(target)|\(data)"
        }
        XCTAssertEqual(pi.count, 1, "expected exactly one PI event, got: \(events)")
        XCTAssertTrue(pi.first?.hasPrefix("php|") == true, "target must be php, got: \(pi)")
        XCTAssertTrue(pi.first?.contains("echo 1;") == true, "data must survive, got: \(pi)")
    }

    /// 非法 UTF-8 字节序列必须用 U+FFFD 替换,而不是静默丢弃整块文本。
    func testAccumulateCharactersReplacesInvalidUTF8() {
        var events: [HTMLParserEvent] = []
        let runContext = HTMLParserRunContext { events.append($0) }
        let bytes: [UInt8] = [0x61, 0xFF, 0x62] // "a" <invalid> "b"
        bytes.withUnsafeBufferPointer { buffer in
            runContext.accumulateCharacters(buffer.baseAddress, length: Int32(buffer.count))
        }
        runContext.flushAccumulatedCharacters()
        XCTAssertEqual(events, [.characters("a\u{FFFD}b")])
    }

    /// 端到端:含非法 UTF-8 的文档,合法文本必须完整存活,非法字节不得导致静默截断。
    /// (本机 libxml2 会把非法字节按 Latin-1 恢复为 ÿþ;若某版本把原始字节透传到
    /// characters 回调,修复后的 Swift 侧会解码为 U+FFFD。两种路径都不丢文本。)
    func testInvalidUTF8InDocumentDoesNotSilentlyDropText() async {
        var bytes = Data("<p>ok ".utf8)
        bytes.append(contentsOf: [0xFF, 0xFE])
        bytes.append(contentsOf: Data(" end</p>".utf8))
        let parser = HTMLParser(data: bytes, encoding: .utf8)
        var text = ""
        for await event in parser.parseEvents() {
            if case .characters(let string) = event {
                text += string
            }
        }
        XCTAssertTrue(text.contains("ok"), "text before invalid bytes must survive, got: \(text)")
        XCTAssertTrue(text.contains("end"), "text after invalid bytes must survive, got: \(text)")
        XCTAssertGreaterThan(text.count, "ok  end".count,
                             "invalid bytes must contribute characters, not vanish, got: \(text)")
    }

    /// abort() 之后,即使 Task 未被取消,回调侧的取消检查也必须立即生效。
    func testAbortIfCancelledReflectsAbortFlag() {
        let runContext = HTMLParserRunContext { _ in }
        XCTAssertFalse(runContext.abortIfCancelled())
        runContext.abort()
        XCTAssertTrue(runContext.abortIfCancelled(),
                      "abortIfCancelled must observe isAborting, not only Task.isCancelled")
    }

    /// C 桥契约:htmlparser_stop 不得使 context 失效;释放统一由 htmlparser_free 负责。
    /// 修复前 stop 会把 context 置 NULL:getter 解引用空指针崩溃,且 free 跳过
    /// htmlFreeParserCtxt 造成泄漏。
    func testStopKeepsParserContextAliveUntilFree() {
        let html = Array("<p>x</p>".utf8)
        let parser = html.withUnsafeBytes { ptr -> htmlparser_parser_t? in
            htmlparser_create(
                ptr.baseAddress,
                Int32(ptr.count),
                nil,
                htmlparser_sax_callbacks(),
                Int32(HTMLPARSER_ENCODING_UTF8)
            )
        }
        XCTAssertNotNil(parser)
        htmlparser_stop(parser)
        // stop 之后 context 必须仍然有效:这些调用在修复前会对空指针解引用。
        _ = htmlparser_line_number(parser)
        _ = htmlparser_column_number(parser)
        _ = htmlparser_system_id(parser)
        _ = htmlparser_public_id(parser)
        htmlparser_free(parser)
    }

    /// 压力冒烟:解析线程与 abort/访问器线程并发交错,不应崩溃或挂起。
    /// 覆盖:parserContext/isAborting 跨线程读写、访问器与 free 的竞态、abort 路径释放。
    func testConcurrentAbortAndAccessorStress() async {
        let html = "<html><body>"
            + (0..<100).map { "<p>item \($0) <b>bold</b> text</p>" }.joined()
            + "</body></html>"
        let data = Data(html.utf8)

        for _ in 0..<50 {
            let parser = HTMLParser(data: data, encoding: .utf8)
            await withTaskGroup(of: Void.self) { group in
                group.addTask {
                    var count = 0
                    for await _ in parser.parseEvents() {
                        count += 1
                        if count == 2 {
                            parser.abortParsing()
                        }
                    }
                }
                group.addTask {
                    for _ in 0..<500 {
                        _ = parser.lineNumber
                        _ = parser.columnNumber
                        _ = parser.systemID
                        _ = parser.publicID
                    }
                    parser.abortParsing()
                }
            }
        }
    }

    /// 正常解析不得因 htmlCtxtUseOptions 返回值检查而误报错误。
    func testNormalParseReportsNoParserError() async {
        let parser = HTMLParser(data: Data("<p>clean</p>".utf8), encoding: .utf8)
        var events: [HTMLParserEvent] = []
        for await event in parser.parseEvents() {
            events.append(event)
        }
        XCTAssertFalse(events.contains { if case .parseError = $0 { return true }; return false },
                       "normal parse must not report errors, got: \(events)")
        XCTAssertNil(parser.error)
    }
}
