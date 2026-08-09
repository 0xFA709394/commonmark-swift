import Foundation

/// 移植自 org.commonmark.testutil.TestResources
///
/// 偏差说明:Java 从 classpath 读资源;Swift 版资源在测试 bundle 中,需调用方传入
/// (SPM 构建为 `Bundle.module`,Xcode 工程构建经测试类定位——见各测试 target 的
/// TestResourceBundle.swift)。
public enum TestResources {

    public static func spec(in bundle: Bundle) -> URL {
        resource(in: bundle, name: "spec")
    }

    public static func gfmSpec(in bundle: Bundle) -> URL {
        resource(in: bundle, name: "gfm-spec")
    }

    public static func regressions(in bundle: Bundle) -> [URL] {
        [
            resource(in: bundle, name: "cmark-regression"),
            resource(in: bundle, name: "commonmark.js-regression"),
        ]
    }

    public static func readAsString(_ url: URL) -> String {
        try! String(contentsOf: url, encoding: .utf8)
    }

    /// 资源可能在 Resources/ 子目录(SPM .copy 保留结构;Xcode synced folder 保留结构),
    /// 也可能被平铺在 bundle 根目录(兜底)。
    private static func resource(in bundle: Bundle, name: String) -> URL {
        if let url = bundle.url(forResource: name, withExtension: "txt", subdirectory: "Resources") {
            return url
        }
        if let url = bundle.url(forResource: name, withExtension: "txt") {
            return url
        }
        preconditionFailure("Missing test resource: \(name).txt")
    }
}
