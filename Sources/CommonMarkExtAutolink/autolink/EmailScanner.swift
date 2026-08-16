/// Scan for email address starting from the trigger character "@".
///
/// Based on RFC 6531, but also scans invalid IDN. Doesn't match IP address in domain part or
/// quoting in local part.
/// 移植自 org.nibor.autolink.internal.EmailScanner(autolink-java 0.12.0)
final class EmailScanner: AutolinkScanner {

    private let domainMustHaveDot: Bool

    init(_ domainMustHaveDot: Bool) {
        self.domainMustHaveDot = domainMustHaveDot
    }

    func scan(_ input: String, _ triggerIndex: Int, _ rewindIndex: Int) -> LinkSpan? {
        let beforeAt = triggerIndex - 1
        let first = findFirst(input, beforeAt, rewindIndex)
        if first == -1 {
            return nil
        }

        let afterAt = triggerIndex + 1
        let last = findLast(input, afterAt)
        if last == -1 {
            return nil
        }

        return LinkSpan(type: .email, beginIndex: first, endIndex: last + 1)
    }

    // See "Local-part" in RFC 5321, plus extensions in RFC 6531
    private func findFirst(_ input: String, _ beginIndex: Int, _ rewindIndex: Int) -> Int {
        var first = -1
        var atomBoundary = true
        if beginIndex >= rewindIndex {
            for i in stride(from: beginIndex, through: rewindIndex, by: -1) {
                let c = input.charAt(i)
                if EmailScanner.localAtomAllowed(c) {
                    first = i
                    atomBoundary = false
                } else if c == "." {
                    if atomBoundary {
                        break
                    }
                    atomBoundary = true
                } else {
                    break
                }
            }
        }
        return first
    }

    // See "Domain" in RFC 5321, plus extension of "sub-domain" in RFC 6531
    private func findLast(_ input: String, _ beginIndex: Int) -> Int {
        var firstInSubDomain = true
        var canEndSubDomain = false
        var firstDot = -1
        var last = -1
        for i in beginIndex..<input.utf16Count {
            let c = input.charAt(i)
            if firstInSubDomain {
                if EmailScanner.subDomainAllowed(c) {
                    last = i
                    firstInSubDomain = false
                    canEndSubDomain = true
                } else {
                    break
                }
            } else {
                if c == "." {
                    if !canEndSubDomain {
                        break
                    }
                    firstInSubDomain = true
                    if firstDot == -1 {
                        firstDot = i
                    }
                } else if c == "-" {
                    canEndSubDomain = false
                } else if EmailScanner.subDomainAllowed(c) {
                    last = i
                    canEndSubDomain = true
                } else {
                    break
                }
            }
        }
        if domainMustHaveDot && (firstDot == -1 || firstDot > last) {
            return -1
        } else {
            return last
        }
    }

    // See "Atom" in RFC 5321, "atext" in RFC 5322
    private static func localAtomAllowed(_ c: Character) -> Bool {
        if Scanners.isAlnum(c) || Scanners.isNonAscii(c) {
            return true
        }
        switch c {
        case "!", "#", "$", "%", "&", "'", "*", "+", "-", "/", "=", "?", "^", "_", "`", "{", "|",
            "}", "~":
            return true
        default:
            return false
        }
    }

    // See "sub-domain" in RFC 5321. Extension in RFC 6531 is simplified, this can also match
    // invalid domains.
    private static func subDomainAllowed(_ c: Character) -> Bool {
        Scanners.isAlnum(c) || Scanners.isNonAscii(c)
    }
}
