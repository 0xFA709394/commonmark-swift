/// Type of extracted link.
///
/// 移植自 org.nibor.autolink.LinkType(autolink-java 0.12.0)
enum LinkType: CaseIterable {
    /// URL such as `http://example.com`
    case url
    /// Email address such as `foo@example.com`
    case email
    /// URL such as `www.example.com`
    case www
}
