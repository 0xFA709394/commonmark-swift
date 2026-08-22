import XCTest
import UIKit
import CommonMark
@testable import MarkdownUIDemo

/// CMKCoreText 示例移植的完整性扫描:plist 可加载、27 个 HTML 文件逐一渲染非空不崩溃。
final class HtmlSnippetsSweepTests: XCTestCase {

    private static func snippetEntries() -> [[String: Any]] {
        guard let path = HtmlSnippetsViewController.resourcePath(name: "Snippets", ofType: "plist"),
            let entries = NSArray(contentsOfFile: path) as? [[String: Any]]
        else { return [] }
        return entries
    }

    func testSnippetsPlistLoadsAllEntries() {
        let entries = Self.snippetEntries()
        XCTAssertEqual(entries.count, 27)
        for entry in entries {
            XCTAssertNotNil(entry["Title"] as? String)
            XCTAssertNotNil(entry["Description"] as? String)
            XCTAssertNotNil(entry["File"] as? String)
        }
    }

    /// 每个示例文件:资源存在、可读取、渲染产出非空(允许占位/容错,但不允许空输出或崩溃)。
    func testAllSnippetFilesRenderNonEmpty() {
        let entries = Self.snippetEntries()
        XCTAssertFalse(entries.isEmpty)
        let view = MarkdownView(frame: .zero, textContainer: nil)
        var failures: [String] = []
        for entry in entries {
            guard let file = entry["File"] as? String else {
                failures.append("(missing File key)")
                continue
            }
            guard let url = HtmlSnippetsViewController.resourceURL(file: file),
                let contents = try? String(contentsOf: url, encoding: .utf8)
            else {
                failures.append("\(file): resource unreadable")
                continue
            }
            view.html = contents
            if view.attributedText.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                failures.append("\(file): rendered empty")
            }
        }
        XCTAssertTrue(failures.isEmpty, "failures: \(failures.joined(separator: "; "))")
    }

    /// 列表 cell 路径:每条 Description 均可渲染非空。
    func testAllSnippetDescriptionsRenderNonEmpty() {
        let entries = Self.snippetEntries()
        let view = MarkdownView(frame: .zero, textContainer: nil)
        for entry in entries {
            guard let description = entry["Description"] as? String else { continue }
            view.html = description
            XCTAssertFalse(
                view.attributedText.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                "empty render for \(entry["Title"] ?? "?")")
        }
    }

    /// Image.html 中的 <img src="Oliver.jpg"> 应解析到 app bundle 内文件并量出尺寸。
    func testSnippetImageResolvesBundleImage() {
        guard let url = HtmlSnippetsViewController.resourceURL(file: "Image.html"),
            let contents = try? String(contentsOf: url, encoding: .utf8)
        else {
            XCTFail("Image.html unreadable")
            return
        }
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.html = contents
        var foundSizedAttachment = false
        view.attributedText.enumerateAttribute(
            .attachment, in: NSRange(location: 0, length: view.attributedText.length)
        ) { value, _, _ in
            // 内化 builder 的 TextAttachment 是 internal;图片解析成功时基类 image 属性非空
            if let attachment = value as? NSTextAttachment, attachment.image != nil {
                foundSizedAttachment = true
            }
        }
        XCTAssertTrue(foundSizedAttachment, "no resolved image attachment found")
    }
}
