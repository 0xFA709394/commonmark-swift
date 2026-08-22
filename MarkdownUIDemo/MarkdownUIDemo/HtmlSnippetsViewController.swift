import UIKit
import CommonMark

/// CMKCoreText HTML 示例列表(移植自 CMKCoreText Demo 的 DemoSnippetsViewController):
/// 读取 Snippets.plist,cell 内嵌 MarkdownView 渲染 HTML 描述,点击进详情。
final class HtmlSnippetsViewController: UITableViewController {

    private struct Snippet {
        let title: String
        let descriptionHtml: String
        let file: String
    }

    private var snippets: [Snippet] = []
    /// 行高测量用的共享视图(描述为 HTML,需渲染后量高)。
    private let sizingView = MarkdownView(frame: .zero, textContainer: nil)

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "CMKCoreText HTML 示例"
        tableView.register(HtmlSnippetCell.self, forCellReuseIdentifier: "cell")
        loadSnippets()
    }

    private func loadSnippets() {
        guard let path = Self.resourcePath(name: "Snippets", ofType: "plist"),
            let entries = NSArray(contentsOfFile: path) as? [[String: Any]]
        else { return }
        snippets = entries.compactMap { entry in
            guard let title = entry["Title"] as? String,
                let description = entry["Description"] as? String,
                let file = entry["File"] as? String
            else { return nil }
            return Snippet(title: title, descriptionHtml: description, file: file)
        }
    }

    /// HtmlSnippets 目录资源;兼容资源落在子目录或 bundle 根两种布局。
    static func resourcePath(name: String, ofType type: String) -> String? {
        Bundle.main.path(forResource: name, ofType: type, inDirectory: "HtmlSnippets")
            ?? Bundle.main.path(forResource: name, ofType: type)
    }

    static func resourceURL(file: String) -> URL? {
        Bundle.main.url(forResource: file, withExtension: nil, subdirectory: "HtmlSnippets")
            ?? Bundle.main.url(forResource: file, withExtension: nil)
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        snippets.count
    }

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        let snippet = snippets[indexPath.row]
        sizingView.html = snippet.descriptionHtml
        let textHeight = sizingView.sizeThatFits(
            CGSize(width: tableView.bounds.width - 32, height: .greatestFiniteMagnitude)
        ).height
        return 8 + 20 + 4 + textHeight + 8
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath) as! HtmlSnippetCell
        let snippet = snippets[indexPath.row]
        cell.configure(title: snippet.title, descriptionHtml: snippet.descriptionHtml)
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let snippet = snippets[indexPath.row]
        navigationController?.pushViewController(
            HtmlSnippetDetailViewController(title: snippet.title, file: snippet.file), animated: true)
    }
}

/// 列表 cell:标题 + 非滚动 MarkdownView 渲染 HTML 描述。
final class HtmlSnippetCell: UITableViewCell {

    private let titleLabel = UILabel()
    private let snippetView = MarkdownView(frame: .zero, textContainer: nil)

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        titleLabel.font = .preferredFont(forTextStyle: .headline)
        snippetView.isScrollEnabled = false
        snippetView.isUserInteractionEnabled = false
        snippetView.backgroundColor = .clear
        snippetView.textContainerInset = .zero

        for view in [titleLabel, snippetView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(view)
        }
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            titleLabel.heightAnchor.constraint(equalToConstant: 20),
            snippetView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            snippetView.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            snippetView.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            snippetView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func configure(title: String, descriptionHtml: String) {
        titleLabel.text = title
        snippetView.html = descriptionHtml
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        titleLabel.text = nil
        snippetView.html = ""
    }
}
