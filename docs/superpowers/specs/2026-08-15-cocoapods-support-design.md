# CocoaPods 支持设计

- **日期**: 2026-08-15
- **状态**: 已批准(v2,2026-08-15 修订)
- **目标**: 为 commonmark-swift 添加 CocoaPods 集成支持,与现有 SPM / Xcode 工程两种集成方式并存

## 修订记录

- **v1(已废弃)**:多 podspec 方案(13 个 podspec,每模块一个)。已实施并全部通过
  lint,但用户要求改为单 podspec 结构,v1 的 podspec 文件将被删除。
- **v2(当前)**:单 podspec + subspecs。因单 pod 只产出一个模块,需为源码中的库内
  跨模块 import 添加 `#if !COCOAPODS` 条件编译守卫(用户已确认接受)。

## 背景与约束

本库是纯 Swift 的 CommonMark 实现(移植自 commonmark-java),SPM 下划分为 13 个 library
product(核心 CommonMark、10 个扩展、CommonMarkTestUtil、CommonMarkUI)。扩展源码中存在
跨模块 import(70 个文件含 `import CommonMark` 等库内 import)。

关键技术约束:**CocoaPods 中一个 pod(含其所有 subspecs)只编译出一个模块**。合并为
单模块后,库内跨模块 import 会变成"没有这样的模块"而编译失败。解决方案:

```swift
#if !COCOAPODS
import CommonMark
#endif
```

CocoaPods 编译 pod 源码时向 swiftc 传 `-D COCOAPODS`(已从 lint 构建日志实证);SPM 与
Xcode 工程构建不定义该宏,import 保留,**两种构建行为均不变**。

用户已确认的决策:

- 许可证:BSD-2-Clause(与上游 commonmark-java 一致),新增 LICENSE 文件
- pod 名:`commonmark-swift`(避免与 trunk 上已有的 `CommonMark` pod 冲突),
  `module_name = 'CommonMark'`(消费方 `import CommonMark` 不变)
- 初始版本:`0.1.0`,source 指向 git tag `v#{version}`
- 接受为 70 个文件添加 `#if !COCOAPODS` 守卫 + 1 处重命名(见下)
- 扩展 subspec 采用简短命名(如 `pod 'commonmark-swift/GFMTables'`)

## 模块合并冲突检测

对 13 个源码目录做类型重名扫描,仅 1 处冲突:

- `CommonMark/Internal/Util/LinkScanner.swift`:`enum LinkScanner`(internal 工具)
- `CommonMarkExtAutolink/autolink/LinkScanner.swift`:`protocol LinkScanner`(internal)

两者均为 internal,无公开 API 影响。修法:Autolink 侧重命名为 `AutolinkScanner`
(含文件改名 `AutolinkScanner.swift`),core 侧不动。

## 总体结构

仓库根目录保留**唯一** `commonmark-swift.podspec`(v1 的 13 个 podspec 删除):

| subspec | 源码 | 依赖 |
|---|---|---|
| `Core`(default_subspecs) | `Sources/CommonMark/**/*.swift` + `entities.txt` 资源 | — |
| `GFMStrikethrough` | `Sources/CommonMarkExtGFMStrikethrough/**/*.swift` | Core |
| `Ins` | `Sources/CommonMarkExtIns/**/*.swift` | Core |
| `HeadingAnchor` | `Sources/CommonMarkExtHeadingAnchor/**/*.swift` | Core |
| `TaskListItems` | `Sources/CommonMarkExtTaskListItems/**/*.swift` | Core |
| `ImageAttributes` | `Sources/CommonMarkExtImageAttributes/**/*.swift` | Core |
| `Autolink` | `Sources/CommonMarkExtAutolink/**/*.swift` | Core |
| `YAMLFrontMatter` | `Sources/CommonMarkExtYAMLFrontMatter/**/*.swift` | Core |
| `GFMTables` | `Sources/CommonMarkExtGFMTables/**/*.swift` | Core |
| `GFMAlerts` | `Sources/CommonMarkExtGFMAlerts/**/*.swift` | Core |
| `Footnotes` | `Sources/CommonMarkExtFootnotes/**/*.swift` | Core |
| `TestUtil` | `Sources/CommonMarkTestUtil/**/*.swift`(含 `import XCTest`) | Core |
| `UI` | `Sources/CommonMarkUI/**/*.swift` | Core + 全部 10 个扩展 |
| `SmokeTests`(test_spec) | `CocoaPodsTests/SmokeTests/**/*.swift` | — |

使用方式:

```ruby
pod 'commonmark-swift'              # 仅核心
pod 'commonmark-swift/GFMTables'    # 核心 + 表格扩展
pod 'commonmark-swift/UI'           # 全家桶(核心 + 全部扩展 + UI 组件)
```

## podspec 全文(commonmark-swift.podspec)

```ruby
Pod::Spec.new do |s|
  s.name         = 'commonmark-swift'
  s.module_name  = 'CommonMark'
  s.version      = '0.1.0'
  s.summary      = 'CommonMark/Markdown parser and renderer in pure Swift'
  s.description  = <<-DESC
纯 Swift 实现的 CommonMark/Markdown 解析与渲染库,移植自 commonmark-java。
包含核心解析/渲染(HTML、Markdown、XML)、多个 GFM 扩展以及 UIKit 渲染组件,
以 subspec 按需组合。
  DESC
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.default_subspecs = 'Core'

  s.subspec 'Core' do |core|
    core.source_files = 'Sources/CommonMark/**/*.swift'
    core.resources    = 'Sources/CommonMark/Resources/entities.txt'
  end

  # 10 个扩展 subspec:source_files 指向对应 Sources/CommonMarkExt<Name> 目录,
  # 均声明 ss.dependency 'commonmark-swift/Core'

  # TestUtil:ss.frameworks = 'XCTest',依赖 Core

  # UI:依赖 Core 与全部 10 个扩展 subspec

  s.test_spec 'SmokeTests' do |test_spec|
    test_spec.source_files = 'CocoaPodsTests/SmokeTests/**/*.swift'
  end
end
```

## 源码改动(共两类,v2 新增)

1. **库内 import 守卫(70 个文件)**:对 `Sources/CommonMarkExt*`、
   `Sources/CommonMarkTestUtil`、`Sources/CommonMarkUI` 下的 .swift 文件,将连续的
   `import CommonMark` / `import CommonMarkExt<Name>` / `import CommonMarkTestUtil`
   行段包入 `#if !COCOAPODS` / `#endif`。`import Foundation` / `UIKit` / `XCTest`
   等系统 import 不动。机械化批量处理,以 `git diff` 全量审查。
2. **重命名**:`CommonMarkExtAutolink` 的 `protocol LinkScanner` → `AutolinkScanner`
   (含文件改名),消除与 core `enum LinkScanner` 的合并冲突。

既有事实(v1 已验证,继续有效):

- `Html5Entities.swift` 的 `#if SWIFT_PACKAGE / #else Bundle(for:)` 分支在 CocoaPods
  下自动走后者,`s.resources` 拷贝的 `entities.txt` 可定位,无需改动
- `Scanner` 已显式限定为 `CommonMark.Scanner`(v1 实施中修复,CocoaPods umbrella
  header 会引入 Foundation 造成裸 `Scanner` 歧义);合并模块后该限定仍合法

## LICENSE

新增 BSD-2-Clause `LICENSE` 文件,版权行两行:

```
Copyright (c) 2015, Robin Stocker
Copyright (c) 2026, suxinde
```

第一行为上游 commonmark-java 的原始版权声明(BSD-2-Clause 要求再分发时保留);
第二行为本库作者。许可正文与上游 `LICENSE.txt` 相同(已核实原文)。

## 平台与特殊说明

- 统一 `ios 16.0 / macOS 13.0`(对齐 Package.swift)
- UI subspec 源文件均有 `#if canImport(UIKit)` 包裹,macOS 下为空实现,与 SPM 现状一致
- TestUtil subspec 依赖 XCTest,仅供集成方测试 target 使用
- 发布后需打 git tag `v0.1.0`,`s.source` 的 tag 引用方才生效

## 验证

1. `pod lib lint commonmark-swift.podspec --allow-warnings`:默认覆盖全部 subspec ×
   iOS/macOS 双平台,并运行 SmokeTests 冒烟测试(验证 entities.txt 运行时加载)
2. `pod lib lint commonmark-swift.podspec --allow-warnings --use-libraries`:
   静态库集成路径
3. `swift build` + `swift test`(568 个测试):确认 SPM 侧零影响
4. `xcodebuild` 构建 CommonMark.xcodeproj 的框架 scheme:确认 Xcode 工程集成零影响
5. 全部通过后提醒维护者打 git tag `v0.1.0`;发布到私有 specs 仓库或 trunk 由维护者决定

## 风险

- 70 个文件的守卫改动为机械变换,但需 `git diff` 审查 + SPM 全量测试兜底——已有
  `swift test`(568 用例)与 xcodeproj 构建双重验证,风险低
- 合并模块后可能出现扫描未覆盖的重名(如跨模块同成员扩展);以 lint 编译为最终判定,
  出现问题在实施中就地修复
