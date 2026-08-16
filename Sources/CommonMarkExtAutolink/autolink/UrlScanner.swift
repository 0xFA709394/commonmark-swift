/// Scan for URLs starting from the trigger character ":", requires "://".
///
/// Based on RFC 3986.
/// 移植自 org.nibor.autolink.internal.UrlScanner(autolink-java 0.12.0)
final class UrlScanner: AutolinkScanner {

    func scan(_ input: String, _ triggerIndex: Int, _ rewindIndex: Int) -> LinkSpan? {
        let length = input.utf16Count
        let afterSlashSlash = triggerIndex + 3
        if afterSlashSlash >= length || input.charAt(triggerIndex + 1) != "/"
            || input.charAt(triggerIndex + 2) != "/"
        {
            return nil
        }

        let first = findFirst(input, triggerIndex - 1, rewindIndex)
        if first == -1 {
            return nil
        }

        let last = Scanners.findUrlEnd(input, afterSlashSlash)
        if last == -1 {
            return nil
        }

        return LinkSpan(type: .url, beginIndex: first, endIndex: last + 1)
    }

    // See "scheme" in RFC 3986
    private func findFirst(_ input: String, _ beginIndex: Int, _ rewindIndex: Int) -> Int {
        var first = -1
        var digit = -1
        if beginIndex >= rewindIndex {
            for i in stride(from: beginIndex, through: rewindIndex, by: -1) {
                let c = input.charAt(i)
                if Scanners.isAlpha(c) {
                    first = i
                } else if Scanners.isDigit(c) {
                    digit = i
                } else if !UrlScanner.schemeSpecial(c) {
                    break
                }
            }
        }
        if first > 0 && first - 1 == digit {
            // We don't want to extract "abc://foo" out of "1abc://foo".
            // ".abc://foo" and others are ok though, as they feel more like separators.
            first = -1
        }
        return first
    }

    private static func schemeSpecial(_ c: Character) -> Bool {
        switch c {
        case "+", "-", ".":
            return true
        default:
            return false
        }
    }
}
