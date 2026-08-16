#if !COCOAPODS
import CommonMark
#endif
import Foundation

/// Reader for files containing examples of CommonMark source and the expected HTML rendering
/// (e.g. spec.txt).
///
/// 移植自 org.commonmark.testutil.example.ExampleReader
public final class ExampleReader {

    /// Java: "#{1,6} *(.*)"
    private static let sectionPattern = try! NSRegularExpression(pattern: "#{1,6} *(.*)")
    private static let exampleStartMarker = "```````````````````````````````` example"

    private let content: String
    private let filename: String

    private var state = State.before
    private var section = ""
    // The gfm spec has additional text after the example marker for their additions,
    // e.g. "table"
    private var info = ""
    private var source = ""
    private var html = ""
    private var exampleNumber = 0

    private var examples: [Example] = []

    private init(_ content: String, _ filename: String) {
        self.content = content
        self.filename = filename
    }

    public static func readExamples(_ url: URL) -> [Example] {
        let content = try! String(contentsOf: url, encoding: .utf8)
        return ExampleReader(content, url.lastPathComponent).read()
    }

    public static func readExamples(_ url: URL, _ info: String) -> [Example] {
        readExamples(url).filter { $0.info.contains(info) }
    }

    public static func readExampleSources(_ url: URL) -> [String] {
        readExamples(url).map(\.source)
    }

    private func read() -> [Example] {
        resetContents()
        // 按行处理(不带终止符;spec 文件均为 \n)
        content.enumerateLines { line, _ in
            self.processLine(line)
        }
        return examples
    }

    private func processLine(_ line: String) {
        switch state {
        case .before:
            let range = NSRange(location: 0, length: line.utf16Count)
            if let matcher = ExampleReader.sectionPattern.firstMatch(in: line, range: range),
                matcher.range == range
            {
                let groupRange = matcher.range(at: 1)
                section = line.utf16Substring(from: groupRange.location, to: NSMaxRange(groupRange))
                exampleNumber = 0
            }
            if line.hasPrefix(ExampleReader.exampleStartMarker) {
                info = String(line.dropFirst(ExampleReader.exampleStartMarker.utf16Count))
                    .trimmingCharacters(in: .whitespaces)
                state = .source
                exampleNumber += 1
            }
        case .source:
            if line == "." {
                state = .html
            } else {
                // examples use "rightwards arrow" to show tab
                let processedLine = line.replacingOccurrences(of: "\u{2192}", with: "\t")
                source.append(processedLine)
                source.append("\n")
            }
        case .html:
            if line == "````````````````````````````````" {
                state = .before
                let example = Example(
                    filename: filename,
                    section: section,
                    info: info,
                    exampleNumber: exampleNumber,
                    source: source,
                    html: html)
                examples.append(example)
                resetContents()
            } else {
                html.append(line)
                html.append("\n")
            }
        }
    }

    private func resetContents() {
        source = ""
        html = ""
    }

    private enum State {
        case before
        case source
        case html
    }
}
