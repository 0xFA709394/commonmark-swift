/// Factory for instantiating new attribute providers when rendering is done.
///
/// 移植自 org.commonmark.renderer.html.AttributeProviderFactory
public protocol AttributeProviderFactory {
    /// Create a new attribute provider.
    ///
    /// - Parameter context: for this attribute provider
    /// - Returns: an AttributeProvider
    func create(_ context: AttributeProviderContext) -> AttributeProvider
}
