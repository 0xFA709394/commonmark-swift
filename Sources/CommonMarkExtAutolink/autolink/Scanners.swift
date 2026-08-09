import Foundation

/// 移植自 org.nibor.autolink.internal.Scanners(autolink-java 0.12.0)
enum Scanners {

    static func isAlpha(_ c: Character) -> Bool {
        (c >= "A" && c <= "Z") || (c >= "a" && c <= "z")
    }

    static func isDigit(_ c: Character) -> Bool {
        c >= "0" && c <= "9"
    }

    static func isAlnum(_ c: Character) -> Bool {
        isAlpha(c) || isDigit(c)
    }

    static func isNonAscii(_ c: Character) -> Bool {
        guard let scalar = c.unicodeScalars.first, c.unicodeScalars.count == 1 else { return true }
        return scalar.value >= 0x80
    }

    static func findUrlEnd(_ input: String, _ beginIndex: Int) -> Int {
        var round = 0
        var square = 0
        var curly = 0
        var singleQuote = false
        var last = -1
        loop: for i in beginIndex..<input.utf16Count {
            let c = input.charAt(i)
            switch c {
            case "\u{0}", "\u{1}", "\u{2}", "\u{3}", "\u{4}", "\u{5}", "\u{6}", "\u{7}", "\u{8}",
                "\t", "\n", "\u{B}", "\u{C}", "\r", "\u{E}", "\u{F}", "\u{10}", "\u{11}", "\u{12}",
                "\u{13}", "\u{14}", "\u{15}", "\u{16}", "\u{17}", "\u{18}", "\u{19}", "\u{1A}",
                "\u{1B}", "\u{1C}", "\u{1D}", "\u{1E}", "\u{1F}",
                // These are part of "fragment percent-encode set" which means they need to be
                // percent-encoded in an URL:
                // https://url.spec.whatwg.org/#fragment-percent-encode-set
                " ", "\"", "<", ">", "`", "\u{7F}", "\u{80}", "\u{81}", "\u{82}", "\u{83}",
                "\u{84}", "\u{85}", "\u{86}", "\u{87}", "\u{88}", "\u{89}", "\u{8A}", "\u{8B}",
                "\u{8C}", "\u{8D}", "\u{8E}", "\u{8F}", "\u{90}", "\u{91}", "\u{92}", "\u{93}",
                "\u{94}", "\u{95}", "\u{96}", "\u{97}", "\u{98}", "\u{99}", "\u{9A}", "\u{9B}",
                "\u{9C}", "\u{9D}", "\u{9E}", "\u{9F}",
                // The above can never be part of an URL, so stop now. See RFC 3986 and RFC 3987.
                // Some characters are not in the above list, even they are not in "unreserved"
                // or "reserved":   '\\', '^', '{', '|', '}'
                // The reason for this is that other link detectors also allow them. Also see
                // below, we require the braces to be balanced.
                "\u{A0}",  // no-break space
                "\u{2000}",  // en quad
                "\u{2001}",  // em quad
                "\u{2002}",  // en space
                "\u{2003}",  // em space
                "\u{2004}",  // three-per-em space
                "\u{2005}",  // four-per-em space
                "\u{2006}",  // six-per-em space
                "\u{2007}",  // figure space
                "\u{2008}",  // punctuation space
                "\u{2009}",  // thin space
                "\u{200A}",  // hair space
                "\u{2028}",  // line separator
                "\u{2029}",  // paragraph separator
                "\u{202F}",  // narrow no-break space
                "\u{205F}",  // medium mathematical space
                "\u{3000}":  // ideographic space
                // While these are allowed by RFC 3987, they are Unicode whitespace characters
                // that look like a space, so it would be confusing not to end URLs.
                // They are also excluded from IDNs by some browsers.
                break loop
            case "?", "!", ".", ",", ":", ";":
                // These may be part of an URL but not at the end
                break
            case "/":
                // This may be part of an URL and at the end, but not if the previous character
                // can't be the end of an URL
                if last == i - 1 {
                    last = i
                }
            case "(":
                round += 1
            case ")":
                round -= 1
                if round >= 0 {
                    last = i
                } else {
                    // More closing than opening brackets, stop now
                    break loop
                }
            case "[":
                // Allowed in IPv6 address host
                square += 1
            case "]":
                // Allowed in IPv6 address host
                square -= 1
                if square >= 0 {
                    last = i
                } else {
                    // More closing than opening brackets, stop now
                    break loop
                }
            case "{":
                curly += 1
            case "}":
                curly -= 1
                if curly >= 0 {
                    last = i
                } else {
                    // More closing than opening brackets, stop now
                    break loop
                }
            case "'":
                singleQuote = !singleQuote
                if !singleQuote {
                    last = i
                }
            default:
                last = i
            }
        }
        return last
    }
}
