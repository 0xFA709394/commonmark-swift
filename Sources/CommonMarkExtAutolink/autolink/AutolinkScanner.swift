/// 移植自 org.nibor.autolink.internal.Scanner(autolink-java 0.12.0)
protocol AutolinkScanner {
    /// - Parameters:
    ///   - input: input text
    ///   - triggerIndex: the index at which the trigger character for this scanner was
    ///   - rewindIndex: the index that can maximally be rewound to (either the very first
    ///     character of the input or the character after the last matched link)
    /// - Returns: the matched link, or nil if no link matched
    func scan(_ input: String, _ triggerIndex: Int, _ rewindIndex: Int) -> LinkSpan?
}
