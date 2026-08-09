/// The types of strings that can be automatically turned into links.
///
/// 移植自 org.commonmark.ext.autolink.AutolinkType
public enum AutolinkType: CaseIterable {
    /// URL such as `http://example.com`
    case url
    /// Email address such as `foo@example.com`
    case email
    /// URL such as `www.example.com`
    case www
}
