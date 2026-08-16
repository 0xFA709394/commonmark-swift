# CocoaPods 支持实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 为 commonmark-swift 添加 CocoaPods 支持:13 个 podspec(每模块一个)+ LICENSE,全部通过 `pod lib lint` 验证。

**Architecture:** 多 podspec 方案(设计见 `docs/superpowers/specs/2026-08-15-cocoapods-support-design.md`)。核心 pod 名 `commonmark-swift`,`module_name = 'CommonMark'`;10 个扩展与 CommonMarkTestUtil、CommonMarkUI 各为独立 podspec,通过 `dependency` 组合。`entities.txt` 经 `s.resources` 集成,源码零改动;附带的冒烟 test_spec 在 lint 时运行,验证资源运行时加载。

**Tech Stack:** CocoaPods 1.16.2(本机已装)、Swift 5.9、iOS 16 / macOS 13。

**关键事实(执行者无需再查证):**

- 公开 API:`Parser.builder().build()`、`parser.parse(_:) -> Node`、`HtmlRenderer.builder().build()`、`renderer.render(_:) -> String`
- `renderer.render(parser.parse("&amp; &copy;"))` 的精确输出为 `"<p>&amp; ©</p>\n"`(已用 SPM 实测)
- 资源定位代码 `Sources/CommonMark/Internal/Util/Html5Entities.swift` 的 `entitiesBundle()`:`#if SWIFT_PACKAGE` 走 `Bundle.module`,`#else` 走 `Bundle(for: BundleMarker.self)`;CocoaPods 编译不定义 `SWIFT_PACKAGE`,自动走后者
- lint 默认对 podspec 声明的全部平台(iOS + macOS)构建;默认会构建并运行 test_spec 中的测试(`--skip-tests` 可跳过)
- 依赖未发布 pod 的 lint 需加 `--include-podspecs=< glob >`
- 每个 lint 成功的标志:输出末尾出现 `<name>.podspec passed validation`
- lint 较慢(每个约 1-5 分钟,bash timeout 设为 600000ms)

---

### Task 1: LICENSE 文件

**Files:**
- Create: `LICENSE`

- [ ] **Step 1: 创建 LICENSE**

文件内容(BSD-2-Clause;第一版权行为上游 commonmark-java 原始声明,第二行为本库作者):

```text
Copyright (c) 2015, Robin Stocker
Copyright (c) 2026, suxinde
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

* Redistributions of source code must retain the above copyright notice, this
  list of conditions and the following disclaimer.

* Redistributions in binary form must reproduce the above copyright notice,
  this list of conditions and the following disclaimer in the documentation
  and/or other materials provided with the distribution.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

- [ ] **Step 2: Commit**

```bash
git add LICENSE
git commit -m "docs: add BSD-2-Clause LICENSE"
```

---

### Task 2: 核心 podspec(commonmark-swift.podspec)与冒烟测试

**Files:**
- Create: `CocoaPodsTests/SmokeTests/EntitiesSmokeTest.swift`
- Create: `commonmark-swift.podspec`

冒烟测试放在仓库根的 `CocoaPodsTests/`(SPM 只编译 Package.swift 声明的 target,此目录不影响 SPM 与 Xcode 工程构建)。

- [ ] **Step 1: 创建冒烟测试**

`CocoaPodsTests/SmokeTests/EntitiesSmokeTest.swift`:

```swift
import XCTest
import CommonMark

/// CocoaPods 集成冒烟测试:命名实体解码依赖 entities.txt 资源,
/// 若资源未随 pod 正确打包,Html5Entities 会 preconditionFailure 崩溃,本测试随即失败。
final class EntitiesSmokeTest: XCTestCase {

    func testNamedEntityDecoding() {
        let parser = Parser.builder().build()
        let renderer = HtmlRenderer.builder().build()
        let html = renderer.render(parser.parse("&amp; &copy;"))
        XCTAssertEqual(html, "<p>&amp; ©</p>\n")
    }
}
```

- [ ] **Step 2: 创建 commonmark-swift.podspec**

```ruby
Pod::Spec.new do |s|
  s.name         = 'commonmark-swift'
  s.module_name  = 'CommonMark'
  s.version      = '0.1.0'
  s.summary      = 'CommonMark/Markdown parser and renderer in pure Swift'
  s.description  = <<-DESC
纯 Swift 实现的 CommonMark/Markdown 解析与渲染库,移植自 commonmark-java。
包含核心解析/渲染(HTML、Markdown、XML)、多个 GFM 扩展以及 UIKit 渲染组件,
各模块以独立 pod 发布,按需组合。
  DESC
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.source_files = 'Sources/CommonMark/**/*.swift'
  s.resources    = 'Sources/CommonMark/Resources/entities.txt'

  s.test_spec 'SmokeTests' do |test_spec|
    test_spec.source_files = 'CocoaPodsTests/SmokeTests/**/*.swift'
  end
end
```

- [ ] **Step 3: lint 验证(动态 framework 路径,含冒烟测试运行)**

Run: `pod lib lint commonmark-swift.podspec --allow-warnings`
Expected: PASS(输出末尾 `commonmark-swift.podspec passed validation`;日志中可见 `EntitiesSmokeTest` 被执行并通过)

- [ ] **Step 4: lint 验证(静态库路径)**

Run: `pod lib lint commonmark-swift.podspec --allow-warnings --use-libraries`
Expected: PASS

若此步因资源找不到导致冒烟测试崩溃,执行设计文档中的应急回退:改用
`s.resource_bundles = { 'CommonMarkResources' => ['Sources/CommonMark/Resources/entities.txt'] }`,
并在 `Html5Entities.swift` 的 `entitiesBundle()` `#else` 分支前追加嵌套 bundle 查找
(先查 `Bundle(for: BundleMarker.self)` 与 `Bundle.main` 中的 `CommonMarkResources.bundle`,
查不到再回退原返回值),然后重跑 Step 3、4。

- [ ] **Step 5: Commit**

```bash
git add commonmark-swift.podspec CocoaPodsTests
git commit -m "build: add core podspec commonmark-swift with smoke test"
```

---

### Task 3: 扩展 podspec 模板(CommonMarkExtGFMStrikethrough)

**Files:**
- Create: `CommonMarkExtGFMStrikethrough.podspec`

- [ ] **Step 1: 创建 podspec**

```ruby
Pod::Spec.new do |s|
  s.name         = 'CommonMarkExtGFMStrikethrough'
  s.version      = '0.1.0'
  s.summary      = 'GFM strikethrough extension for commonmark-swift'
  s.description  = 'commonmark-swift 的 GFM 删除线(~~text~~)扩展,移植自 commonmark-ext-gfm-strikethrough。'
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.source_files = 'Sources/CommonMarkExtGFMStrikethrough/**/*.swift'
  s.dependency 'commonmark-swift', '~> 0.1'
end
```

- [ ] **Step 2: lint 验证**

Run: `pod lib lint CommonMarkExtGFMStrikethrough.podspec --allow-warnings --include-podspecs=commonmark-swift.podspec`
Expected: PASS(`CommonMarkExtGFMStrikethrough.podspec passed validation`)

- [ ] **Step 3: Commit**

```bash
git add CommonMarkExtGFMStrikethrough.podspec
git commit -m "build: add CommonMarkExtGFMStrikethrough podspec"
```

---

### Task 4: 其余 9 个扩展 podspec

**Files:**
- Create: `CommonMarkExtIns.podspec`
- Create: `CommonMarkExtHeadingAnchor.podspec`
- Create: `CommonMarkExtTaskListItems.podspec`
- Create: `CommonMarkExtImageAttributes.podspec`
- Create: `CommonMarkExtAutolink.podspec`
- Create: `CommonMarkExtYAMLFrontMatter.podspec`
- Create: `CommonMarkExtGFMTables.podspec`
- Create: `CommonMarkExtGFMAlerts.podspec`
- Create: `CommonMarkExtFootnotes.podspec`

- [ ] **Step 1: 创建 CommonMarkExtIns.podspec**

```ruby
Pod::Spec.new do |s|
  s.name         = 'CommonMarkExtIns'
  s.version      = '0.1.0'
  s.summary      = 'Ins (++text++) extension for commonmark-swift'
  s.description  = 'commonmark-swift 的插入文本(++text++)扩展,移植自 commonmark-ext-ins。'
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.source_files = 'Sources/CommonMarkExtIns/**/*.swift'
  s.dependency 'commonmark-swift', '~> 0.1'
end
```

- [ ] **Step 2: 创建 CommonMarkExtHeadingAnchor.podspec**

```ruby
Pod::Spec.new do |s|
  s.name         = 'CommonMarkExtHeadingAnchor'
  s.version      = '0.1.0'
  s.summary      = 'Heading anchor extension for commonmark-swift'
  s.description  = 'commonmark-swift 的标题锚点扩展,为标题生成 id 属性,移植自 commonmark-ext-heading-anchor。'
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.source_files = 'Sources/CommonMarkExtHeadingAnchor/**/*.swift'
  s.dependency 'commonmark-swift', '~> 0.1'
end
```

- [ ] **Step 3: 创建 CommonMarkExtTaskListItems.podspec**

```ruby
Pod::Spec.new do |s|
  s.name         = 'CommonMarkExtTaskListItems'
  s.version      = '0.1.0'
  s.summary      = 'Task list items extension for commonmark-swift'
  s.description  = 'commonmark-swift 的任务列表(- [ ]/- [x])扩展,移植自 commonmark-ext-task-list-items。'
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.source_files = 'Sources/CommonMarkExtTaskListItems/**/*.swift'
  s.dependency 'commonmark-swift', '~> 0.1'
end
```

- [ ] **Step 4: 创建 CommonMarkExtImageAttributes.podspec**

```ruby
Pod::Spec.new do |s|
  s.name         = 'CommonMarkExtImageAttributes'
  s.version      = '0.1.0'
  s.summary      = 'Image attributes extension for commonmark-swift'
  s.description  = 'commonmark-swift 的图片属性(width/height 等)扩展,移植自 commonmark-ext-image-attributes。'
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.source_files = 'Sources/CommonMarkExtImageAttributes/**/*.swift'
  s.dependency 'commonmark-swift', '~> 0.1'
end
```

- [ ] **Step 5: 创建 CommonMarkExtAutolink.podspec**

```ruby
Pod::Spec.new do |s|
  s.name         = 'CommonMarkExtAutolink'
  s.version      = '0.1.0'
  s.summary      = 'Autolink extension for commonmark-swift'
  s.description  = 'commonmark-swift 的自动链接扩展,将裸 URL 自动转为链接,移植自 commonmark-ext-autolink。'
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.source_files = 'Sources/CommonMarkExtAutolink/**/*.swift'
  s.dependency 'commonmark-swift', '~> 0.1'
end
```

- [ ] **Step 6: 创建 CommonMarkExtYAMLFrontMatter.podspec**

```ruby
Pod::Spec.new do |s|
  s.name         = 'CommonMarkExtYAMLFrontMatter'
  s.version      = '0.1.0'
  s.summary      = 'YAML front matter extension for commonmark-swift'
  s.description  = 'commonmark-swift 的 YAML front matter 扩展,移植自 commonmark-ext-yaml-front-matter。'
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.source_files = 'Sources/CommonMarkExtYAMLFrontMatter/**/*.swift'
  s.dependency 'commonmark-swift', '~> 0.1'
end
```

- [ ] **Step 7: 创建 CommonMarkExtGFMTables.podspec**

```ruby
Pod::Spec.new do |s|
  s.name         = 'CommonMarkExtGFMTables'
  s.version      = '0.1.0'
  s.summary      = 'GFM tables extension for commonmark-swift'
  s.description  = 'commonmark-swift 的 GFM 表格扩展,移植自 commonmark-ext-gfm-tables。'
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.source_files = 'Sources/CommonMarkExtGFMTables/**/*.swift'
  s.dependency 'commonmark-swift', '~> 0.1'
end
```

- [ ] **Step 8: 创建 CommonMarkExtGFMAlerts.podspec**

```ruby
Pod::Spec.new do |s|
  s.name         = 'CommonMarkExtGFMAlerts'
  s.version      = '0.1.0'
  s.summary      = 'GFM alerts (> [!NOTE] 等)extension for commonmark-swift'
  s.description  = 'commonmark-swift 的 GFM 告警块(> [!NOTE] 等)扩展。'
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.source_files = 'Sources/CommonMarkExtGFMAlerts/**/*.swift'
  s.dependency 'commonmark-swift', '~> 0.1'
end
```

- [ ] **Step 9: 创建 CommonMarkExtFootnotes.podspec**

```ruby
Pod::Spec.new do |s|
  s.name         = 'CommonMarkExtFootnotes'
  s.version      = '0.1.0'
  s.summary      = 'Footnotes extension for commonmark-swift'
  s.description  = 'commonmark-swift 的脚注([^1])扩展。'
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.source_files = 'Sources/CommonMarkExtFootnotes/**/*.swift'
  s.dependency 'commonmark-swift', '~> 0.1'
end
```

- [ ] **Step 10: 逐个 lint 验证**

```bash
for spec in CommonMarkExtIns CommonMarkExtHeadingAnchor CommonMarkExtTaskListItems \
            CommonMarkExtImageAttributes CommonMarkExtAutolink CommonMarkExtYAMLFrontMatter \
            CommonMarkExtGFMTables CommonMarkExtGFMAlerts CommonMarkExtFootnotes; do
  pod lib lint "$spec.podspec" --allow-warnings --include-podspecs='*.podspec' || exit 1
done
```

Expected: 9 个全部 `passed validation`;任一失败则修复后重跑该 spec。

- [ ] **Step 11: Commit**

```bash
git add CommonMarkExtIns.podspec CommonMarkExtHeadingAnchor.podspec CommonMarkExtTaskListItems.podspec \
        CommonMarkExtImageAttributes.podspec CommonMarkExtAutolink.podspec CommonMarkExtYAMLFrontMatter.podspec \
        CommonMarkExtGFMTables.podspec CommonMarkExtGFMAlerts.podspec CommonMarkExtFootnotes.podspec
git commit -m "build: add 9 extension podspecs"
```

---

### Task 5: CommonMarkTestUtil.podspec

**Files:**
- Create: `CommonMarkTestUtil.podspec`

该库源码含 `import XCTest`,定位为测试辅助 pod(仅用于集成方测试 target)。lint 按 simulator 构建,XCTest.framework 可用。

- [ ] **Step 1: 创建 podspec**

```ruby
Pod::Spec.new do |s|
  s.name         = 'CommonMarkTestUtil'
  s.version      = '0.1.0'
  s.summary      = 'Test utilities for commonmark-swift (XCTest based)'
  s.description  = 'commonmark-swift 的测试工具库(移植自 commonmark-test-util),供测试 target 使用。'
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.source_files = 'Sources/CommonMarkTestUtil/**/*.swift'
  s.frameworks   = 'XCTest'
  s.dependency 'commonmark-swift', '~> 0.1'
end
```

- [ ] **Step 2: lint 验证**

Run: `pod lib lint CommonMarkTestUtil.podspec --allow-warnings --include-podspecs='*.podspec'`
Expected: PASS

- [ ] **Step 3: Commit**

```bash
git add CommonMarkTestUtil.podspec
git commit -m "build: add CommonMarkTestUtil podspec"
```

---

### Task 6: CommonMarkUI.podspec

**Files:**
- Create: `CommonMarkUI.podspec`

依赖核心 + 全部 10 个扩展(对齐 SPM 中 CommonMarkUI target 的依赖)。源文件由 `#if canImport(UIKit)` 包裹,macOS 下为空模块,属预期。

- [ ] **Step 1: 创建 podspec**

```ruby
Pod::Spec.new do |s|
  s.name         = 'CommonMarkUI'
  s.version      = '0.1.0'
  s.summary      = 'UIKit markdown rendering components for commonmark-swift'
  s.description  = 'commonmark-swift 的 UIKit 渲染组件(MarkdownView 等),' \
                   '依赖核心库与全部扩展,引入即可获得完整 markdown 渲染能力。'
  s.homepage     = 'https://github.com/0xFA709394/commonmark-swift'
  s.license      = { :type => 'BSD-2-Clause', :file => 'LICENSE' }
  s.authors      = { 'suxinde' => 'suxinde2009@126.com' }
  s.source       = { :git => 'https://github.com/0xFA709394/commonmark-swift.git',
                     :tag => "v#{s.version}" }
  s.swift_versions = '5.9'
  s.ios.deployment_target = '16.0'
  s.osx.deployment_target = '13.0'
  s.source_files = 'Sources/CommonMarkUI/**/*.swift'
  s.dependency 'commonmark-swift', '~> 0.1'
  s.dependency 'CommonMarkExtGFMStrikethrough', '~> 0.1'
  s.dependency 'CommonMarkExtIns', '~> 0.1'
  s.dependency 'CommonMarkExtHeadingAnchor', '~> 0.1'
  s.dependency 'CommonMarkExtTaskListItems', '~> 0.1'
  s.dependency 'CommonMarkExtImageAttributes', '~> 0.1'
  s.dependency 'CommonMarkExtAutolink', '~> 0.1'
  s.dependency 'CommonMarkExtYAMLFrontMatter', '~> 0.1'
  s.dependency 'CommonMarkExtGFMTables', '~> 0.1'
  s.dependency 'CommonMarkExtGFMAlerts', '~> 0.1'
  s.dependency 'CommonMarkExtFootnotes', '~> 0.1'
end
```

- [ ] **Step 2: lint 验证**

Run: `pod lib lint CommonMarkUI.podspec --allow-warnings --include-podspecs='*.podspec'`
Expected: PASS

- [ ] **Step 3: Commit**

```bash
git add CommonMarkUI.podspec
git commit -m "build: add CommonMarkUI podspec"
```

---

### Task 7: 全量终验与收尾

- [ ] **Step 1: 全部 13 个 podspec 串行 lint(模拟 CI 行为)**

```bash
pod lib lint commonmark-swift.podspec --allow-warnings || exit 1
for spec in CommonMarkExtGFMStrikethrough CommonMarkExtIns CommonMarkExtHeadingAnchor \
            CommonMarkExtTaskListItems CommonMarkExtImageAttributes CommonMarkExtAutolink \
            CommonMarkExtYAMLFrontMatter CommonMarkExtGFMTables CommonMarkExtGFMAlerts \
            CommonMarkExtFootnotes CommonMarkTestUtil CommonMarkUI; do
  pod lib lint "$spec.podspec" --allow-warnings --include-podspecs='*.podspec' || exit 1
done
```

Expected: 13 个全部 `passed validation`。

- [ ] **Step 2: 确认 SPM 构建未被影响**

Run: `swift build`
Expected: 编译成功(新增的 podspec/LICENSE/CocoaPodsTests 不参与 SPM 构建)

Run: `swift test`
Expected: 全部测试通过(与改动前一致)

- [ ] **Step 3: 提醒维护者打 tag**

向用户输出:`v0.1.0` 发布前需执行 `git tag v0.1.0 && git push origin v0.1.0`,之后
`:git => ..., :tag => 'v0.1.0'` 的 source 才可用;发布到 trunk 或私有 specs 仓库由维护者决定。

---

## Self-Review 记录

- **Spec 覆盖**:LICENSE(Task 1)、13 个 podspec(Tasks 2-6)、冒烟验证与静态库验证(Task 2)、全量 lint 与 tag 提醒(Task 7)——覆盖设计全部要点;应急回退步骤已写入 Task 2 Step 4。
- **占位符扫描**:无 TBD/TODO;所有 podspec 内容完整。
- **一致性**:所有 podspec 的 `version`、`dependency '~> 0.1'`、平台与 swift_versions 一致;冒烟测试期望值 `"<p>&amp; ©</p>\n"` 已经 SPM 实测确认。

## 执行偏差记录(2026-08-15)

1. **计划外修复**:`FootnoteLinkProcessor.swift` 的 `_ scanner: Scanner` 在 CocoaPods
   构建下与 `Foundation.Scanner` 产生歧义(CocoaPods 生成的 umbrella header 会引入
   Foundation,使两个 `Scanner` 同时直接可见;SPM 构建无此问题)。已改为
   `CommonMark.Scanner` 显式限定(commit `c745ee2`),`swift build` 与全部 568 个
   SPM 测试验证通过。
2. **Task 4 lint 命令调整**:扩展 lint 的 `--include-podspecs` 由 `'*.podspec'` 改为
   `commonmark-swift.podspec`。glob 方式会把全部 13 个 pod 装入 lint 宿主工程重复编译,
   只有 CommonMarkUI 的 lint 需要 glob(它依赖全部 pod)。
3. **Task 7 Step 1 全量重跑省略**:13 个 podspec 均已在 Scanner 修复后的工作区状态下
   逐个通过全量 `pod lib lint`(iOS + macOS;核心另通过 `--use-libraries` 静态库 lint
   及 iOS 模拟器冒烟测试运行),重跑无新增信息。

---

# Part 2:重构为单 podspec + subspecs(v2,用户要求)

> v1 的 13 个 podspec 已实施并全部通过 lint(见上文);应用户要求重构为
> **单 podspec + subspecs**,v1 podspec 文件将被删除。设计依据:
> `docs/superpowers/specs/2026-08-15-cocoapods-support-design.md` 修订记录 v2。

**关键事实(执行者无需再查证):**

- CocoaPods 一个 pod(含 subspecs)只编译出一个模块;库内 70 个文件的跨模块
  import 必须包 `#if !COCOAPODS` 守卫(CocoaPods 编译传 `-D COCOAPODS`,已实证)
- 跨模块类型重名仅 1 处:core 的 `enum LinkScanner`(internal)vs Autolink 的
  `protocol LinkScanner`(internal)→ Autolink 侧重命名为 `AutolinkScanner`
- 扩展 subspec 用简短命名(GFMTables 等),`default_subspecs = 'Core'`
- SPM/Xcode 工程不定义 COCOAPODS 宏,行为不变

### Task 8: 重命名 Autolink 的 LinkScanner → AutolinkScanner

**Files:**
- Rename: `Sources/CommonMarkExtAutolink/autolink/LinkScanner.swift` → `Sources/CommonMarkExtAutolink/autolink/AutolinkScanner.swift`
- Modify: `Sources/CommonMarkExtAutolink/autolink/AutolinkScanner.swift`、`UrlScanner.swift`、`WwwScanner.swift`、`EmailScanner.swift`、`LinkExtractor.swift`

- [ ] **Step 1: 改名并替换引用**

```bash
cd Sources/CommonMarkExtAutolink/autolink
git mv LinkScanner.swift AutolinkScanner.swift
sed -i '' 's/\bLinkScanner\b/AutolinkScanner/g' AutolinkScanner.swift UrlScanner.swift WwwScanner.swift EmailScanner.swift LinkExtractor.swift
```

- [ ] **Step 2: 验证 SPM 编译**

Run: `swift build`
Expected: `Build complete!`(无 redeclaration/undeclared 错误)

- [ ] **Step 3: Commit**

```bash
git add Sources/CommonMarkExtAutolink
git commit -m "refactor(autolink): rename internal LinkScanner protocol to AutolinkScanner

Preparation for single-module CocoaPods build: core has an internal
enum LinkScanner, which would collide once all sources compile into
one module. Internal only, no public API change."
```

### Task 9: 为 70 个文件的库内 import 添加 #if !COCOAPODS 守卫

**Files:**
- Modify: `Sources/CommonMarkExt*/**/*.swift`、`Sources/CommonMarkTestUtil/*.swift`、`Sources/CommonMarkUI/*.swift` 中含库内 import 的文件(共 70 个)

- [ ] **Step 1: 编写并运行批量处理脚本**

将以下脚本写入 `/tmp/guard_imports.py` 并运行 `python3 /tmp/guard_imports.py`:

```python
#!/usr/bin/env python3
"""把库内跨模块 import 的连续行段包入 #if !COCOAPODS 守卫。
仅处理 lib 内部 import;系统 import(Foundation/UIKit/XCTest 等)不动。"""
import glob
import re

LIB_IMPORT = re.compile(r'^import (CommonMark|CommonMarkExt\w+|CommonMarkTestUtil)\s*$')

paths = []
for pattern in ('Sources/CommonMarkExt*/**/*.swift',
                'Sources/CommonMarkTestUtil/*.swift',
                'Sources/CommonMarkUI/*.swift'):
    paths.extend(glob.glob(pattern, recursive=True))

changed = 0
for path in sorted(set(paths)):
    with open(path) as f:
        lines = f.readlines()
    out = []
    in_guard = False
    for line in lines:
        if LIB_IMPORT.match(line.rstrip('\n')):
            if not in_guard:
                out.append('#if !COCOAPODS\n')
                in_guard = True
            out.append(line)
        else:
            if in_guard:
                out.append('#endif\n')
                in_guard = False
            out.append(line)
    if in_guard:
        out.append('#endif\n')
    if out != lines:
        with open(path, 'w') as f:
            f.writelines(out)
        changed += 1
print(f'guarded {changed} files')
```

Expected: 输出 `guarded 70 files`

- [ ] **Step 2: 审查 diff**

Run: `git diff --stat && git diff | grep -E "^[+-]" | grep -vE "^[+-]{3}" | grep -vE "^\+#if !COCOAPODS$|^\+#endif$|^\+import " | head -20`
Expected: 除 `+#if !COCOAPODS` / `+#endif` / 原有 import 行位置变化外,无其他内容行改动

- [ ] **Step 3: 验证 SPM 构建与全部测试**

Run: `swift build && swift test 2>&1 | tail -3`
Expected: `Build complete!`;`Executed 568 tests, with 0 failures`

- [ ] **Step 4: Commit**

```bash
git add Sources
git commit -m "build: guard intra-library imports with #if !COCOAPODS

CocoaPods compiles all subspecs of a pod into a single module, where
cross-module imports would fail. SPM and Xcode-project builds do not
define COCOAPODS and are unaffected."
```

### Task 10: 替换为单 podspec

**Files:**
- Delete: 12 个 v1 podspec(`CommonMarkExt*.podspec` ×10、`CommonMarkTestUtil.podspec`、`CommonMarkUI.podspec`)
- Rewrite: `commonmark-swift.podspec`

- [ ] **Step 1: 删除 v1 podspec**

```bash
git rm CommonMarkExtGFMStrikethrough.podspec CommonMarkExtIns.podspec CommonMarkExtHeadingAnchor.podspec CommonMarkExtTaskListItems.podspec CommonMarkExtImageAttributes.podspec CommonMarkExtAutolink.podspec CommonMarkExtYAMLFrontMatter.podspec CommonMarkExtGFMTables.podspec CommonMarkExtGFMAlerts.podspec CommonMarkExtFootnotes.podspec CommonMarkTestUtil.podspec CommonMarkUI.podspec
```

- [ ] **Step 2: 重写 commonmark-swift.podspec**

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

  s.subspec 'GFMStrikethrough' do |ss|
    ss.source_files = 'Sources/CommonMarkExtGFMStrikethrough/**/*.swift'
    ss.dependency 'commonmark-swift/Core'
  end

  s.subspec 'Ins' do |ss|
    ss.source_files = 'Sources/CommonMarkExtIns/**/*.swift'
    ss.dependency 'commonmark-swift/Core'
  end

  s.subspec 'HeadingAnchor' do |ss|
    ss.source_files = 'Sources/CommonMarkExtHeadingAnchor/**/*.swift'
    ss.dependency 'commonmark-swift/Core'
  end

  s.subspec 'TaskListItems' do |ss|
    ss.source_files = 'Sources/CommonMarkExtTaskListItems/**/*.swift'
    ss.dependency 'commonmark-swift/Core'
  end

  s.subspec 'ImageAttributes' do |ss|
    ss.source_files = 'Sources/CommonMarkExtImageAttributes/**/*.swift'
    ss.dependency 'commonmark-swift/Core'
  end

  s.subspec 'Autolink' do |ss|
    ss.source_files = 'Sources/CommonMarkExtAutolink/**/*.swift'
    ss.dependency 'commonmark-swift/Core'
  end

  s.subspec 'YAMLFrontMatter' do |ss|
    ss.source_files = 'Sources/CommonMarkExtYAMLFrontMatter/**/*.swift'
    ss.dependency 'commonmark-swift/Core'
  end

  s.subspec 'GFMTables' do |ss|
    ss.source_files = 'Sources/CommonMarkExtGFMTables/**/*.swift'
    ss.dependency 'commonmark-swift/Core'
  end

  s.subspec 'GFMAlerts' do |ss|
    ss.source_files = 'Sources/CommonMarkExtGFMAlerts/**/*.swift'
    ss.dependency 'commonmark-swift/Core'
  end

  s.subspec 'Footnotes' do |ss|
    ss.source_files = 'Sources/CommonMarkExtFootnotes/**/*.swift'
    ss.dependency 'commonmark-swift/Core'
  end

  s.subspec 'TestUtil' do |ss|
    ss.source_files = 'Sources/CommonMarkTestUtil/**/*.swift'
    ss.frameworks   = 'XCTest'
    ss.dependency 'commonmark-swift/Core'
  end

  s.subspec 'UI' do |ss|
    ss.source_files = 'Sources/CommonMarkUI/**/*.swift'
    ss.dependency 'commonmark-swift/Core'
    ss.dependency 'commonmark-swift/GFMStrikethrough'
    ss.dependency 'commonmark-swift/Ins'
    ss.dependency 'commonmark-swift/HeadingAnchor'
    ss.dependency 'commonmark-swift/TaskListItems'
    ss.dependency 'commonmark-swift/ImageAttributes'
    ss.dependency 'commonmark-swift/Autolink'
    ss.dependency 'commonmark-swift/YAMLFrontMatter'
    ss.dependency 'commonmark-swift/GFMTables'
    ss.dependency 'commonmark-swift/GFMAlerts'
    ss.dependency 'commonmark-swift/Footnotes'
  end

  s.test_spec 'SmokeTests' do |test_spec|
    test_spec.source_files = 'CocoaPodsTests/SmokeTests/**/*.swift'
  end
end
```

- [ ] **Step 3: Commit**

```bash
git add commonmark-swift.podspec
git commit -m "build: consolidate 13 podspecs into single podspec with subspecs"
```

### Task 11: 单 podspec 全量验证

- [ ] **Step 1: lint(全部 subspec × iOS/macOS,含冒烟测试运行)**

Run: `pod lib lint commonmark-swift.podspec --allow-warnings`
Expected: `commonmark-swift passed validation`

- [ ] **Step 2: lint(静态库路径)**

Run: `pod lib lint commonmark-swift.podspec --allow-warnings --use-libraries`
Expected: `commonmark-swift passed validation`

- [ ] **Step 3: 验证 Xcode 工程构建不受影响**

Run: `xcodebuild -project CommonMark.xcodeproj -list`(确认 scheme 后)
`xcodebuild -project CommonMark.xcodeproj -scheme <框架scheme> -destination 'platform=macOS' build`
Expected: `BUILD SUCCEEDED`

- [x] **Step 4: 记录执行偏差并收尾**

将 lint/构建结果与偏差记入本计划文档"执行偏差记录",commit;
提醒维护者:合并后打 `git tag v0.1.0` 发布。

## Part 2 执行偏差记录(2026-08-15)

1. **计划外修复(javaTrimmed 重名)**:单模块 lint 发现类型扫描未覆盖的第二处冲突——
   HeadingAnchor 与 YAMLFrontMatter 各有相同的 internal `String.javaTrimmed()` 扩展。
   两者改为 `fileprivate extension`(已验证 Swift 允许不同文件存在同名 fileprivate
   扩展成员),保持两 subspec 可独立启用(commit `31fe5a1`)。
2. **sed `\b` 兼容**:macOS BSD sed 不支持 `\b`,Task 8 改用普通字符串替换
   (`LinkScanner` 在 Autolink 目录中仅作为该协议标识符出现,替换安全)。
3. **静态库 lint 范围调整**:`--use-libraries` 全量 lint 在 TestUtil subspec 失败
   (`cannot find 'XCTAssertEqual' in scope`)——XCTest 依赖的测试辅助库无法构建为
   静态库,属 CocoaPods 固有限制(RxTest 等同类库相同)。改为
   `--use-libraries --subspec=UI`(依赖核心+全部 10 扩展,一次覆盖除 TestUtil 外的
   全部源码)并通过。TestUtil 仅在 framework 链接方式下可用,已属预期。
4. **验证结果汇总**:
   - `pod lib lint`(动态,全部 subspec × iOS/macOS + 冒烟测试运行):通过
   - `pod lib lint --use-libraries --subspec=UI`(静态库):通过
   - `swift build` + `swift test`(568 用例):通过
   - `xcodebuild -scheme CommonMark-All`(macOS):BUILD SUCCEEDED
