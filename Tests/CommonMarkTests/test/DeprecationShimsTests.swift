import XCTest
@testable import CommonMark

/// 锁定 deprecated 旧 API 的转发行为:与新 API 输出一致即视为兼容。
/// 本文件刻意调用 deprecated API,build warning 属预期(见计划
/// docs/superpowers/plans/2026-08-27-swift-idiomatic-api.md 头部 warning 白名单)。
final class DeprecationShimsTests: XCTestCase {

    func testParserBuilderEquivalentToConfiguration() {
        let markdown = "# Hi\n\n- a\n- b\n"
        let oldResult = Parser.builder().includeSourceSpans(.blocksAndInlines).build().parse(markdown)
        let newResult = Parser { $0.includeSourceSpans = .blocksAndInlines }.parse(markdown)
        XCTAssertEqual(HtmlRenderer().render(oldResult), HtmlRenderer().render(newResult))
        XCTAssertEqual(oldResult.sourceSpans.count, newResult.sourceSpans.count)
    }

    func testHtmlRendererBuilderEquivalentToConfiguration() {
        let doc = Parser().parse("a <b>c</b> & d")
        let oldHtml = HtmlRenderer.builder().escapeHtml(true).build().render(doc)
        let newHtml = HtmlRenderer { $0.escapeHtml = true }.render(doc)
        XCTAssertEqual(oldHtml, newHtml)
    }

    func testBlockContinueStatics() {
        // atIndex/atColumn 与 enum case 同名;静态方法标了 @_disfavoredOverload,
        // 旧写法在无显式 optional 标注时会静默落到 case 上(语义不变,见 BlockContinue.swift 注释)。
        // 显式函数类型标注命中 deprecated 转发本身;两种形态的结果都必须等于对应 case。
        let atIndex: (Int) -> BlockContinue? = BlockContinue.atIndex
        let atColumn: (Int) -> BlockContinue? = BlockContinue.atColumn
        if case .atIndex(3)? = atIndex(3) {} else { XCTFail("atIndex 转发失败") }
        if case .atColumn(4)? = atColumn(4) {} else { XCTFail("atColumn 转发失败") }
        if case .atIndex(3) = BlockContinue.atIndex(3) {} else { XCTFail("atIndex case 解析失败") }
        if case .finished? = BlockContinue.finished() {} else { XCTFail("finished 转发失败") }
        XCTAssertNil(BlockContinue.none())
    }

    func testBlockStartStatics() {
        final class StubBlock: CustomBlock {}
        final class StubBlockParser: AbstractBlockParser {
            private let stubBlock = StubBlock()
            override var block: Block { stubBlock }
        }
        let start = BlockStart.of(StubBlockParser()).atIndex(3)
        XCTAssertEqual(start.newIndex, 3)
        XCTAssertEqual(start.blockParsers.count, 1)
        XCTAssertNil(BlockStart.none())
    }

    func testSourceSpanOf() {
        XCTAssertEqual(
            SourceSpan.of(1, 2, 3, 4),
            SourceSpan(lineIndex: 1, columnIndex: 2, inputIndex: 3, length: 4))
    }

    func testSourceLineOf() {
        let line = SourceLine.of("abc", SourceSpan.of(0, 1, 2, 3))
        XCTAssertEqual(line.content, "abc")
        XCTAssertEqual(line.sourceSpan, SourceSpan(lineIndex: 0, columnIndex: 1, inputIndex: 2, length: 3))
    }

    func testSourceLinesFactories() {
        XCTAssertTrue(SourceLines.empty().lines.isEmpty)

        let single = SourceLines.of(SourceLine(content: "a", span: nil))
        XCTAssertEqual(single.lines.count, 1)
        XCTAssertEqual(single.content, "a")

        let multiple = SourceLines.of([SourceLine(content: "a", span: nil), SourceLine(content: "b", span: nil)])
        XCTAssertEqual(multiple.lines.count, 2)
        XCTAssertEqual(multiple.content, "a\nb")
    }

    func testOrderedMapPutGet() {
        let map = OrderedMap()
        map.put("a", "1")
        XCTAssertEqual(map.get("a"), "1")
        XCTAssertEqual(map["a"], "1")
        map["b"] = "2"
        XCTAssertEqual(map.get("b"), "2")
        // put 替换已有键保持插入序,与下标行为一致
        map.put("a", "3")
        XCTAssertEqual(map["a"], "3")
        XCTAssertEqual(map.entries.map(\.key), ["a", "b"])
    }

    func testCharactersStatics() {
        XCTAssertTrue(Characters.isBlank("  \t "))
        XCTAssertFalse(Characters.isBlank("  x"))
        XCTAssertTrue(Characters.hasNonSpace("  x"))
        XCTAssertEqual(Characters.find("x", "aax", 0), "aax".firstIndex(of: "x", from: 0))
        XCTAssertEqual(Characters.findLineBreak("ab\ncd", 0), "ab\ncd".firstLineBreakIndex(from: 0))
        XCTAssertTrue(Characters.isSpaceOrTab("a b", 1))
        XCTAssertEqual(Characters.skip(" ", "  a", 0, 3), "  a".skip(" ", from: 0, to: 3))
        XCTAssertEqual(Characters.skipSpaceTab(" \ta", 0, 3), " \ta".skipSpaceTab(from: 0, to: 3))
        XCTAssertEqual(Characters.skipSpaceTabBackwards("a \t", 2, 0), "a \t".skipSpaceTabBackwards(from: 2, to: 0))
        XCTAssertEqual(Characters.skipBackwards(" ", "a  ", 2, 0), "a  ".skipBackwards(" ", from: 2, to: 0))
    }
}
