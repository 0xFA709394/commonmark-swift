Pod::Spec.new do |s|
  s.name         = 'commonmark-swift'
  s.module_name  = 'CommonMark'
  s.version      = '0.1.1'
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
  s.ios.deployment_target = '15.0'
  s.osx.deployment_target = '13.0'
  s.default_subspecs = 'Core'

  s.subspec 'Core' do |core|
    core.source_files = 'Sources/CommonMark/**/*.swift',
                        'Sources/CommonMarkHTMLParserC/**/*.{c,h}'
    core.public_header_files = 'Sources/CommonMarkHTMLParserC/include/*.h'
    core.resources    = 'Sources/CommonMark/Resources/entities.txt'
    core.libraries    = 'xml2'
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
    ss.ios.deployment_target = '16.0'
    ss.source_files = 'Sources/CommonMarkUI/**/*.swift'
    ss.resources    = 'Sources/CommonMarkUI/default.css'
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
