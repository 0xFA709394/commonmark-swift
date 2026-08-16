import UIKit
// CocoaPods 下所有 subspec 统一编译进 CommonMark 模块。
import CommonMark

/// 详情页:全屏 MarkdownView 展示一段 markdown。
final class ExampleDetailViewController: UIViewController {

    private let markdownText: String
    private let markdownView = MarkdownView(frame: .zero, textContainer: nil)

    init(title: String, markdown: String) {
        self.markdownText = markdown
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        markdownView.frame = view.bounds
        markdownView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        markdownView.onImageTap = { [weak self] url, alt in
            let alert = UIAlertController(
                title: "点击图片",
                message: "\(alt)\n\(url?.absoluteString ?? "无 URL")",
                preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "好", style: .default))
            self?.present(alert, animated: true)
        }
        markdownView.markdown = markdownText
        view.addSubview(markdownView)
    }
}
