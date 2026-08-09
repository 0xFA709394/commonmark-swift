import Foundation

#if SWIFT_PACKAGE
// SPM 构建:Bundle.module 由 SPM 按 target 生成
let testResourceBundle = Bundle.module
#else
// Xcode 工程构建:资源打进测试 bundle,经标记类定位
final class TestResourceBundleMarker {}

let testResourceBundle = Bundle(for: TestResourceBundleMarker.self)
#endif
