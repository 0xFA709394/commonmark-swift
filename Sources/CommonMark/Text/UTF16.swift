import Foundation

/// 对应 Java `CharSequence` 的最小抽象:`String` 与 `BlockContent` 都遵循。
/// 所有索引/长度均为 UTF-16 码元偏移,与 Java `String.length()`/`charAt(int)` 语义一致。
public protocol CharSequenceLike {
    /// UTF-16 码元数量,等价 Java `CharSequence.length()`
    var utf16Count: Int { get }

    /// 返回 UTF-16 码元偏移处的字符,等价 Java `charAt(int)` 的语义。
    ///
    /// 语义为 **Unicode 标量级**(非字素簇级):偏移处的 Unicode scalar 作为单标量
    /// `Character` 返回——这与 Java 对 BMP 字符的 charAt 行为一致,也避免了 Swift 字素簇
    /// 带来的偏差(如 "\r\n" 是一个字素簇,但解析需要分别看到 "\r" 和 "\n")。
    /// 若偏移落在代理对内部(后半),返回该代理对构成的完整标量字符;
    /// 对 ASCII 比较而言与 Java char 比较行为一致(非 ASCII 字符不等于任何 ASCII char)。
    func charAt(_ utf16Offset: Int) -> Character
}

extension String: CharSequenceLike {
    public var utf16Count: Int { utf16.count }

    public func charAt(_ utf16Offset: Int) -> Character {
        precondition(utf16Offset >= 0 && utf16Offset < utf16.count, "index out of range")
        let idx = utf16.index(utf16.startIndex, offsetBy: utf16Offset)
        if let scalarIdx = idx.samePosition(in: unicodeScalars) {
            return Character(unicodeScalars[scalarIdx])
        }
        // 偏移落在代理对后半(samePosition 返回 nil):回退一个码元取完整标量
        let prevIdx = utf16.index(utf16.startIndex, offsetBy: utf16Offset - 1)
        if let scalarIdx = prevIdx.samePosition(in: unicodeScalars) {
            return Character(unicodeScalars[scalarIdx])
        }
        preconditionFailure("index out of range")
    }

    /// 等价 Java `substring(beginIndex, endIndex)`(UTF-16 码元偏移)。
    /// 边界切在代理对中间时,不完整码元被解码为 U+FFFD(Java 会产生孤立代理;
    /// 解析器不会产生这种调用,差异仅存在于非法输入)。
    ///
    /// 性能:边界在标量边界上时走原生子串快速路径(避免 `String(decoding:)` 的
    /// 验证/修复开销——病态输入下该开销是数量级差异)。
    public func utf16Substring(from begin: Int, to end: Int) -> String {
        precondition(begin >= 0 && end >= begin && end <= utf16.count, "range out of bounds")
        let s = utf16.index(utf16.startIndex, offsetBy: begin)
        let e = utf16.index(utf16.startIndex, offsetBy: end)
        if let cs = String.Index(s, within: self), let ce = String.Index(e, within: self) {
            return String(self[cs..<ce])
        }
        return String(decoding: utf16[s..<e], as: UTF16.self)
    }
}
