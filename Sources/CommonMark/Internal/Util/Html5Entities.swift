import Foundation

/// 移植自 org.commonmark.internal.util.Html5Entities
///
/// 偏差说明:Java 对孤立代理区(0xD800-0xDFFF)的数字实体返回孤立代理字符;
/// Swift `String` 无法表示孤立代理,统一返回 U+FFFD(与 cmark 参考实现行为一致)。
enum Html5Entities {

    private static let namedCharacterReferences: [String: String] = readEntities()

    static func entityToString(_ input: String) -> String {
        if !input.hasPrefix("&") || !input.hasSuffix(";") {
            return input
        }

        var value = String(input.dropFirst().dropLast())
        if value.hasPrefix("#") {
            value = String(value.dropFirst())
            var base = 10
            if value.hasPrefix("x") || value.hasPrefix("X") {
                value = String(value.dropFirst())
                base = 16
            }

            // Java: Integer.parseInt 失败或 codePoint == 0 → U+FFFD
            guard let codePoint = UInt32(value, radix: base), codePoint != 0,
                let scalar = Unicode.Scalar(codePoint)
            else {
                return "\u{FFFD}"
            }
            return String(Character(scalar))
        } else {
            if let s = namedCharacterReferences[value] {
                return s
            } else {
                return input
            }
        }
    }

    private static func readEntities() -> [String: String] {
        guard let url = entitiesBundle().url(forResource: "entities", withExtension: "txt"),
            let content = try? String(contentsOf: url, encoding: .utf8)
        else {
            preconditionFailure("Failed reading data for HTML named character references")
        }
        var entities: [String: String] = [:]
        content.enumerateLines { line, _ in
            if line.isEmpty { return }
            guard let equal = line.firstIndex(of: "=") else { return }
            let key = String(line[line.startIndex..<equal])
            let value = String(line[line.index(after: equal)...])
            entities[key] = value
        }
        entities["NewLine"] = "\n"
        return entities
    }

    /// 资源 bundle:SPM 构建用 Bundle.module;Xcode 工程构建经模块内类定位 framework bundle
    private static func entitiesBundle() -> Bundle {
        #if SWIFT_PACKAGE
        return Bundle.module
        #else
        return Bundle(for: BundleMarker.self)
        #endif
    }
}

/// Xcode 工程构建下的 bundle 定位标记类
private final class BundleMarker {}
