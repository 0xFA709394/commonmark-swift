/// Scan for WWW addresses such as "www.example.org" starting from the trigger character "w".
/// Requires "www." at the beginning and an additional dot in the domain.
///
/// Based on RFC 3986.
/// 移植自 org.nibor.autolink.internal.WwwScanner(autolink-java 0.12.0)
final class WwwScanner: AutolinkScanner {

    func scan(_ input: String, _ triggerIndex: Int, _ rewindIndex: Int) -> LinkSpan? {
        let afterDot = triggerIndex + 4
        if afterDot >= input.utf16Count || !WwwScanner.isWww(input, triggerIndex) {
            return nil
        }

        let first = WwwScanner.findFirst(input, triggerIndex, rewindIndex)
        if first == -1 {
            return nil
        }

        let last = WwwScanner.findLast(input, afterDot)
        if last == -1 {
            return nil
        }

        return LinkSpan(type: .www, beginIndex: first, endIndex: last + 1)
    }

    private static func findFirst(_ input: String, _ beginIndex: Int, _ rewindIndex: Int) -> Int {
        if beginIndex == rewindIndex {
            return beginIndex
        }

        // Is the character before www. allowed?
        if isAllowed(input.charAt(beginIndex - 1)) {
            return beginIndex
        }

        return -1
    }

    private static func findLast(_ input: String, _ beginIndex: Int) -> Int {
        let last = Scanners.findUrlEnd(input, beginIndex)
        if last == -1 {
            return -1
        }

        // Make sure there is at least one dot after the first dot,
        // so www.something is not allowed, but www.something.co.uk is
        var pointer = last
        while true {
            pointer -= 1
            guard pointer > beginIndex else { break }
            if input.charAt(pointer) == "." && pointer > beginIndex {
                return last
            }
        }

        return -1
    }

    private static func isAllowed(_ c: Character) -> Bool {
        c != "." && !Scanners.isAlnum(c)
    }

    private static func isWww(_ input: String, _ triggerIndex: Int) -> Bool {
        input.charAt(triggerIndex + 1) == "w"
            && input.charAt(triggerIndex + 2) == "w"
            && input.charAt(triggerIndex + 3) == "."
    }
}
