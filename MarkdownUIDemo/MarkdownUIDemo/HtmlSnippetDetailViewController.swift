import UIKit
import CommonMark

/// CMKCoreText HTML 示例详情页:全屏 MarkdownView 渲染完整 HTML 文件。
final class HtmlSnippetDetailViewController: UIViewController {

    private let file: String
    private let markdownView = MarkdownView(frame: .zero, textContainer: nil)

    init(title: String, file: String) {
        self.file = file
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
        view.addSubview(markdownView)

        if let url = HtmlSnippetsViewController.resourceURL(file: file),
            let contents = try? String(contentsOf: url, encoding: .utf8)
        {
            markdownView.html = contents
        } else {
            markdownView.text = "无法加载资源:\(file)"
        }
    }
}
